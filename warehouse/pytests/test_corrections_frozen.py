"""The frozen list of copied corrections (_copied_ids.txt): a non-warehouse row loads only if its id is in the list."""
import hashlib
from pathlib import Path

import pytest

from readings_loader import CORRECTION_COLUMNS, LoadError, content_id, corrections_store as cs

FUND = "0000000001"
# Changing the real list needs a change here too (spec section 4; slice 7 final fix wave).
COPIED_IDS_SHA256 = "5ae193d86aed91a721541c9679275c7c4d5c7acf37ff9b47c50cd0d30c4b3a63"


def _row(**over):
    row = {c: "" for c in CORRECTION_COLUMNS}
    row.update(cik=FUND, report_date="2026-03-31", accession="0000000001-26-000001", context_id="c-1", field="cost",
               value="100", kind="value", store="row_corrections", evidence="e", source_file="row_corrections.csv")
    row.update(over)
    row["correction_id"] = content_id(row, CORRECTION_COLUMNS, "correction_id")
    return row


def _new(**over):
    return _row(store="warehouse", expected_value="100", reason="r", author="a", date_added="2026-12-17", **over)


def _copied_store(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row()])
    cs.write_copied_ids(tmp_path, [FUND])
    return tmp_path


def test_an_added_non_warehouse_row_is_refused(tmp_path):
    _copied_store(tmp_path)
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(), _row(context_id="c-2", store="row_corrections")])
    with pytest.raises(LoadError, match=r"0000000001\.csv.*not in _copied_ids.txt"):
        cs.read_store(tmp_path, [FUND])


def test_an_edited_copied_row_is_refused(tmp_path):
    _copied_store(tmp_path)
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(value="101")])
    with pytest.raises(LoadError, match="not in _copied_ids.txt"):
        cs.read_store(tmp_path, [FUND])


def test_untouched_copy_plus_a_new_warehouse_row_loads(tmp_path):
    _copied_store(tmp_path)
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(), _new(context_id="c-2")])
    rows, _, _ = cs.read_store(tmp_path, [FUND])
    assert len(rows) == 2


def test_a_removed_copied_row_still_loads(tmp_path):
    # Removal is caught by the drift view (stg_correction_store_drift), not by the loader.
    _copied_store(tmp_path)
    cs.write_fund(tmp_path / f"{FUND}.csv", [])
    assert cs.read_store(tmp_path, [FUND])[0] == []


def test_a_missing_list_is_an_error_when_there_are_copied_rows(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row()])
    with pytest.raises(LoadError, match="_copied_ids.txt"):
        cs.read_store(tmp_path, [FUND])


def test_a_missing_list_is_fine_with_warehouse_rows_only(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_new()])
    assert len(cs.read_store(tmp_path, [FUND])[0]) == 1


def test_the_lists_are_pinned():
    root = Path(__file__).resolve().parents[1] / "corrections" / cs.COPIED_FILE
    assert hashlib.sha256(root.read_bytes()).hexdigest() == COPIED_IDS_SHA256
    assert (Path(__file__).resolve().parents[1] / "ci" / "fixture" / "corrections" / cs.COPIED_FILE).exists()
