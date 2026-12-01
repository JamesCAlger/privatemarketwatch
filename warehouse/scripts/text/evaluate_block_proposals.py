"""Totals slice T9: the evaluation of the block-remediation agent (kind block of propose_rules.py). Standard library only; reads the run
folder (manifest.tsv, proposals/), writes <run folder>/evaluation.txt and <run folder>/block_proposals.tsv. Runs on a partial folder (a
pilot): a unit with no reply file in either order is counted as not sent.

Usage: python evaluate_block_proposals.py <run_dir>        (or: python evaluate_proposals.py <run_dir> --kind block)

Seeded set (the T7 seeded errors, where the answer is known; the expected cause and row are in the manifest, never in a bundle):
  cause accuracy per order and where fwd and rev agree (expected: drop -> row_missing_from_data, duplicate -> row_counted_twice,
  change x1000 -> value_wrong_scale, other change -> value_wrong_other, move -> row_in_wrong_block); the T7 blind-spot case has no
  bundle (its blocks still tie: no finding, no proposal) and is listed as such; row pointer accuracy (the seeded member's row among
  rows); repeat agreement fwd against rev; confident and wrong (confidence high, cause not the expected one and not cannot_tell).
  Seeded changes of at most 2 printing units (they also look like rounding) are shown as a group of their own, not excused.
Real set (block findings that do not tie): repeat agreement, the distribution of causes and fix kinds, and every proposal, most dollars
first. block_proposals.tsv holds one line per real unit; the record script (record_block_proposals.py) takes only the lines where fwd
and rev agree on cause and fix kind. Nothing here records, accepts or changes anything.
"""
import csv
import json
import sys
from collections import Counter
from decimal import Decimal
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from block_proposal_contract import CAUSES, FIX_KINDS, valid_block_reply  # noqa: E402

HEADER = [
    "Agreement with the seeded answers measures the agent on errors we planted, not on real ones; a real proposal is a lead, not a verdict.",
    "The seeded errors are simple by construction (one row dropped, counted twice, changed or moved). Real blocks can have several causes",
    "at once. A tie of sums is consistency, not correctness. No page was read by a person. Nothing here is recorded or accepted: a",
    "person or a deterministic check decides; the record script writes only proposals where fwd and rev agree.",
]
PROPOSAL_COLS = ["unit_key", "finding_id", "level", "difference", "difference_units", "fwd_state", "rev_state", "agree", "cause",
                 "fix_kind", "confidence", "rows", "fwd_cause", "rev_cause", "fwd_fix_kind", "rev_fix_kind", "fwd_confidence",
                 "rev_confidence", "fwd_rows", "rev_rows", "fwd_reason", "rev_reason"]
CONF_RANK = {"low": 0, "medium": 1, "high": 2}
FINDING_CHECK = "int_block_finding"  # the ledger finding id of a block finding is <check>:<the model's own id>


def read_manifest(run):
    with open(run / "manifest.tsv", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))


def read_reply(run, unit, order):
    """(reply dict or None, state) with state ok, invalid (a .raw.txt or a json that fails the check) or missing."""
    j = run / "proposals" / ("%s_%s.json" % (unit, order))
    r = run / "proposals" / ("%s_%s.raw.txt" % (unit, order))
    if j.exists():
        try:
            p = json.loads(j.read_text(encoding="utf-8"))
        except ValueError:
            return None, "invalid"
        return (p, "ok") if valid_block_reply(p) is None else (None, "invalid")
    if r.exists():
        return None, "invalid"
    return None, "missing"


def pct(a, b):
    return "%d of %d (%s)" % (a, b, ("%.0f%%" % (100.0 * a / b)) if b else "-")


def expected_rows(m):
    return {int(x) for x in (m.get("expected_rows") or "").split(",") if x.strip()}


def evaluate(run):
    """(seeded rows, blind rows, real rows): one dict per unit with both replies and the measures."""
    seeded, blind, real = [], [], []
    for m in read_manifest(run):
        if m["set"] == "seeded_not_bundled":
            blind.append(m)
            continue
        f, fs = read_reply(run, m["unit_key"], "fwd")
        r, rs = read_reply(run, m["unit_key"], "rev")
        u = {"m": m, "fwd": f, "rev": r, "fwd_state": fs, "rev_state": rs}
        u["sent"] = not (fs == "missing" and rs == "missing")
        u["two"] = f is not None and r is not None
        u["agree"] = u["two"] and f["cause"] == r["cause"] and f["fix_kind"] == r["fix_kind"]
        u["cause_agree"] = u["two"] and f["cause"] == r["cause"]
        if m["set"] == "seeded":
            exp, rows = m["expected_cause"], expected_rows(m)
            for o in ("fwd", "rev"):
                p = u[o]
                u[o + "_right"] = p is not None and p["cause"] == exp
                u[o + "_row"] = p is not None and bool(rows & set(p["rows"]))
                u[o + "_conf_wrong"] = (p is not None and p["confidence"] == "high" and p["cause"] != exp
                                        and p["cause"] != "cannot_tell")
            seeded.append(u)
        else:
            real.append(u)
    return seeded, blind, real


def seeded_lines(seeded, blind):
    out = ["", "== Seeded set (T7 seeded errors; the answer is known)"]
    sent = [u for u in seeded if u["sent"]]
    out.append("bundles %d, sent (at least one reply file) %d, not sent %d" % (len(seeded), len(sent), len(seeded) - len(sent)))
    states = Counter((o, u[o + "_state"]) for u in sent for o in ("fwd", "rev"))
    out.append("reply states: " + ", ".join("%s %s %d" % (o, s, n) for (o, s), n in sorted(states.items())))
    groups = [("all", sent)] + [(k, [u for u in sent if u["m"]["case_kind"] == k]) for k in ("drop", "duplicate", "change", "move")]
    # a seeded change of at most 2 printing units also looks like rounding (its hints may say so): shown apart, not excused
    small = [u for u in sent if u["m"]["case_kind"] == "change" and dollars(u["m"], "difference_units") <= 2]
    groups.append(("change_within_2_units", small))
    out.append("group\tunits\tcause right fwd\tcause right rev\tboth agree and right\trow named fwd\trow named rev\trepeat agree (cause)"
               "\trepeat agree (cause and fix)\tconfident and wrong (replies)")
    for name, us in groups:
        if not us:
            continue
        two = [u for u in us if u["two"]]
        n_f = sum(1 for u in us if u["fwd"] is not None)
        n_r = sum(1 for u in us if u["rev"] is not None)
        out.append("\t".join([name, str(len(us)),
                              pct(sum(u["fwd_right"] for u in us), n_f), pct(sum(u["rev_right"] for u in us), n_r),
                              pct(sum(u["cause_agree"] and u["fwd_right"] for u in two), len(two)),
                              pct(sum(u["fwd_row"] for u in us), n_f), pct(sum(u["rev_row"] for u in us), n_r),
                              pct(sum(u["cause_agree"] for u in two), len(two)), pct(sum(u["agree"] for u in two), len(two)),
                              str(sum(u["fwd_conf_wrong"] + u["rev_conf_wrong"] for u in us))]))
    out.append("blind spot (blocks that still tie in their scenario: no finding, no bundle, no proposal; expected cannot_tell or no "
               "finding, so counted as met): %d" % len(blind))
    for m in blind:
        out.append("  case %s block row %s (%s) status %s" % (m["source_id"], m["block_row_index"], m["level"], m["status"]))
    out.append("")
    out.append("Every seeded unit (expected cause and row from the manifest):")
    out.append("unit\tcase_kind\trole\tlevel\texpected\texp_row\tfwd cause\trev cause\tfwd fix\trev fix\tfwd conf\trev conf\tfwd rows\trev rows")
    for u in sorted(seeded, key=lambda u: (u["m"]["case_kind"], u["m"]["source_id"], u["m"]["role"])):
        m, f, r = u["m"], u["fwd"] or {}, u["rev"] or {}
        out.append("\t".join([m["unit_key"], m["case_kind"], m["role"], m["level"], m["expected_cause"], m["expected_rows"],
                              f.get("cause", u["fwd_state"]), r.get("cause", u["rev_state"]), f.get("fix_kind", ""),
                              r.get("fix_kind", ""), f.get("confidence", ""), r.get("confidence", ""),
                              ",".join(map(str, f.get("rows", []))), ",".join(map(str, r.get("rows", [])))]))
    return out


def proposal_row(u):
    m, f, r = u["m"], u["fwd"], u["rev"]
    row = {"unit_key": m["unit_key"], "finding_id": "%s:%s" % (FINDING_CHECK, m["source_id"]), "level": m["level"],
           "difference": m["difference"], "difference_units": m["difference_units"], "fwd_state": u["fwd_state"],
           "rev_state": u["rev_state"], "agree": "yes" if u["agree"] else "no", "cause": "", "fix_kind": "", "confidence": "",
           "rows": ""}
    for o, p in (("fwd", f), ("rev", r)):
        p = p or {}
        row[o + "_cause"] = p.get("cause", "")
        row[o + "_fix_kind"] = p.get("fix_kind", "")
        row[o + "_confidence"] = p.get("confidence", "")
        row[o + "_rows"] = ",".join(map(str, p.get("rows", [])))
        row[o + "_reason"] = " ".join(str(p.get("reason", "")).split())  # one line: the TSV has no quoting
    if u["agree"]:
        row["cause"], row["fix_kind"] = f["cause"], f["fix_kind"]
        # the lower of the two confidences, and the rows both orders name (sorted)
        row["confidence"] = min((f["confidence"], r["confidence"]), key=CONF_RANK.get)
        row["rows"] = ",".join(map(str, sorted(set(f["rows"]) & set(r["rows"]))))
    return row


def dollars(m, column="difference"):
    """The absolute value of a manifest number (difference in dollars by default); 0 when empty."""
    try:
        return abs(Decimal(m[column]))
    except Exception:
        return Decimal(0)


def real_lines(real):
    out = ["", "== Real set (block findings that do not tie; nobody knows the answer)"]
    sent = [u for u in real if u["sent"]]
    out.append("bundles %d, sent (at least one reply file) %d, not sent %d" % (len(real), len(sent), len(real) - len(sent)))
    states = Counter((o, u[o + "_state"]) for u in sent for o in ("fwd", "rev"))
    out.append("reply states: " + ", ".join("%s %s %d" % (o, s, n) for (o, s), n in sorted(states.items())))
    two = [u for u in sent if u["two"]]
    out.append("repeat agreement: cause %s; cause and fix kind %s" % (pct(sum(u["cause_agree"] for u in two), len(two)),
                                                                     pct(sum(u["agree"] for u in two), len(two))))
    for field, keys in (("cause", CAUSES), ("fix_kind", FIX_KINDS)):
        out.append("%s\tfwd\trev\tboth agree" % field)
        cf = Counter(u["fwd"][field] for u in sent if u["fwd"] is not None)
        cr = Counter(u["rev"][field] for u in sent if u["rev"] is not None)
        ca = Counter(u["fwd"][field] for u in two if u["fwd"][field] == u["rev"][field])
        for k in keys:
            out.append("  %s\t%d\t%d\t%d" % (k, cf[k], cr[k], ca[k]))
    out.append("")
    out.append("Every real proposal, most dollars first (difference = our sum minus the printed total):")
    out.append("finding_id\tlevel\tdifference\tunits\tagree\tfwd cause\trev cause\tfwd fix\trev fix\tfwd conf\trev conf\tfwd rows\tfwd reason")
    for u in sorted(sent, key=lambda u: (-dollars(u["m"]), u["m"]["unit_key"])):
        p = proposal_row(u)
        out.append("\t".join([p["finding_id"], p["level"], p["difference"], p["difference_units"], p["agree"],
                              p["fwd_cause"] or u["fwd_state"], p["rev_cause"] or u["rev_state"], p["fwd_fix_kind"], p["rev_fix_kind"],
                              p["fwd_confidence"], p["rev_confidence"], p["fwd_rows"], p["fwd_reason"]]))
    return out


def block_main(run):
    run = Path(run)
    seeded, blind, real = evaluate(run)
    lines = HEADER + seeded_lines(seeded, blind) + real_lines(real)
    text = "\n".join(lines) + "\n"
    (run / "evaluation.txt").write_text(text, encoding="ascii", errors="replace", newline="\n")
    rows = [proposal_row(u) for u in sorted(real, key=lambda u: (-dollars(u["m"]), u["m"]["unit_key"])) if u["sent"]]
    with open(run / "block_proposals.tsv", "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=PROPOSAL_COLS, delimiter="\t", lineterminator="\n", quoting=csv.QUOTE_NONE, escapechar="\\")
        w.writeheader()
        for row in rows:
            w.writerow({k: str(v).replace("\t", " ") for k, v in row.items()})
    print(text.encode("ascii", "replace").decode("ascii"))
    return 0


if __name__ == "__main__":
    sys.exit(block_main(sys.argv[1]))
