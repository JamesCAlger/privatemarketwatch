import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import corrections_rekey as rk  # noqa: E402
from readings_loader import CORRECTION_COLUMNS, content_id  # noqa: E402


def _row(**over):
    row = {c: "" for c in CORRECTION_COLUMNS}
    row.update(cik="0000000001", field="cost", value="1", store="row_corrections", **over)
    row["correction_id"] = content_id(row, CORRECTION_COLUMNS, "correction_id")
    return row


def test_only_the_named_rows_get_a_key():
    a, b = _row(accession="A", identifier="Acme"), _row(accession="A", identifier="Beta")
    rows, changed = rk.rekey([a, b], {a["correction_id"]: ("A", "c-9")})
    assert (rows[0]["accession"], rows[0]["context_id"], rows[0]["identifier"]) == ("A", "c-9", "Acme")
    assert rows[1] == b
    assert [(c["old_id"], c["new_id"]) for c in changed] == [(a["correction_id"], rows[0]["correction_id"])]


def test_a_production_row_id_is_replaced():
    a = _row(row_id="r1")
    rows, _ = rk.rekey([a], {a["correction_id"]: ("A", "c-9")})
    assert (rows[0]["accession"], rows[0]["context_id"], rows[0]["row_id"]) == ("A", "c-9", "")


def test_a_target_in_another_filing_is_refused():
    a = _row(accession="A", identifier="Acme")
    with pytest.raises(ValueError, match="another filing"):
        rk.rekey([a], {a["correction_id"]: ("B", "c-9")})


def test_a_target_with_no_row_is_refused():
    with pytest.raises(ValueError, match="not in the store"):
        rk.rekey([], {"gone": ("A", "c-9")})
