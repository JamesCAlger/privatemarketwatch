"""Text slice L task L0 fix round 2: the generator's `pik_margin` flag (scripts/text/accepted_rules_to_wrappers.py,
pik_margin_mode). The shape text alone cannot tell a margin that includes the PIK part from an all-in rate that does, so
the flag needs a margin role on an EARLIER number of the shape; these tests pin that dependence and the false positives.
Also: the writer keeps the position of entries that are not rate_text. Made-up shapes and wrappers only."""
import importlib.util
import json
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parent.parent
_SPEC = importlib.util.spec_from_file_location("accepted_rules_to_wrappers",
                                               WAREHOUSE / "scripts" / "text" / "accepted_rules_to_wrappers.py")
gen = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(gen)

MARGIN_THEN_PIK = [("spread_pct", 1), ("pik_rate_pct", 2)]
BPS_THEN_PIK = [("spread_bps", 1), ("pik_rate_pct", 2), ("floor_pct", 3)]


def mode(shape, roles, index=2, column="rate_terms", role="pik_rate_pct", whole=False):
    return gen.pik_margin_mode(shape, role, index, roles, column, whole)


def test_incl_on_the_margin_is_included():
    # ceiling: one flag value per shape; "incl", "incl.", "includes" each count
    assert mode("S+#% (incl #% PIK)", MARGIN_THEN_PIK) == "included"
    assert mode("L+#% (incl. #% PIK)", MARGIN_THEN_PIK) == "included"
    assert mode("S+# (Includes #% PIK), #% Floor", BPS_THEN_PIK) == "included"


def test_cash_plus_with_a_margin_role_is_also():
    assert mode("S+# Cash plus #% PIK, #% Floor", BPS_THEN_PIK) == "also"


def test_pik_column_beside_the_cash_column_is_also():
    assert mode("#%", [("pik_rate_pct", 1)], index=1, column="pik_spread_or_rate") == "also"


def test_false_positive_incl_without_a_margin_role():
    # "(incl. #% PIK)" after the all-in rate: the number 1 is the all-in rate, no margin role: not flagged
    assert mode("#% (incl. #% PIK)", [("all_in_rate_pct", 1), ("pik_rate_pct", 2)], column="all_in_rate") is None
    assert mode("#% (incl #% PIK)", [("pik_rate_pct", 2)]) is None


def test_false_positive_margin_role_after_the_pik_number():
    # a margin role that is not before the PIK number does not make the PIK part a part of the margin
    assert mode("#% PIK (incl. S+#%)", [("pik_rate_pct", 1), ("spread_pct", 2)], index=1) is None


def test_false_positive_including_and_inclusive_are_not_includes():
    # decided: only the whole words "incl" and "includes" count; "including" and "inclusive" (and the misspelling
    # "Inlcudes") are left unflagged, never read as the same meaning
    assert mode("S+#% (including #% PIK)", MARGIN_THEN_PIK) is None
    assert mode("S+#% (inclusive of #% PIK)", MARGIN_THEN_PIK) is None
    assert mode("STIBOR+# (Inlcudes #% PIK)", BPS_THEN_PIK[:2]) is None


def test_false_positive_cash_plus_without_a_margin_role():
    assert mode("Cash plus #% PIK", [("pik_rate_pct", 1)], index=1) is None


def test_false_positive_incl_without_pik_and_other_roles():
    assert mode("S+#% (incl #% fee)", [("spread_pct", 1), ("other_number", 2)]) is None
    assert mode("S+#% (incl #% PIK)", MARGIN_THEN_PIK, role="floor_pct") is None
    assert mode("#% PIK", [("pik_rate_pct", 1)], index=1, whole=True) is None
    assert mode("#%", [("pik_rate_pct", 1)], index=1, column="all_in_rate") is None


def test_writer_keeps_entries_of_other_targets_where_they_are(tmp_path):
    cik = "0000000009"
    rule = lambda grade: {"target": "rate_text", "action": "rate_code",
                          "parameter": {"code": "C", "rate": "CDOR", "source_grade": grade}, "evidence": "made up"}
    marker = {"target": "label_marker", "action": "label_marker", "parameter": {"phrase": "x"}, "evidence": "made up"}
    first = {"target": "fair_value", "action": "a", "parameter": {}, "evidence": "made up"}
    path = tmp_path / f"{cik}.json"
    path.write_text(json.dumps({"cik": cik, "reading_rules": [first, rule("owner"), marker]}, indent=2) + "\n",
                    encoding="utf-8")
    assert gen.write_wrappers({cik: [rule("checked")]}, str(tmp_path), [cik]) == 0
    rules = json.loads(path.read_text(encoding="utf-8"))["reading_rules"]
    assert [r["target"] for r in rules] == ["fair_value", "rate_text", "label_marker"]
    assert rules[1]["parameter"]["source_grade"] == "checked"
