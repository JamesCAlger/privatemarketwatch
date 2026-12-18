import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import one_fund_build as ofb  # noqa: E402


def test_a_cik_that_is_not_ten_digits_is_refused(tmp_path):
    with pytest.raises(SystemExit, match="10 digits"):
        ofb.main(["--cik", "123", "--work", str(tmp_path / "w")])


def test_unlinking_a_junction_leaves_the_filings(tmp_path):
    filings = tmp_path / "filings"
    filings.mkdir()
    (filings / "a.txt").write_text("x")
    link = tmp_path / "link"
    ofb._link(filings, link)
    assert (link / "a.txt").exists()
    ofb._unlink(link)
    assert not link.exists()
    assert (filings / "a.txt").read_text() == "x"


def _undeletable(tmp_path):
    # a real folder with a file: _unlink refuses it, which stands in for any unlink failure
    link = tmp_path / "real"
    link.mkdir()
    (link / "keep.txt").write_text("x")
    return link


def test_timing_is_written_and_an_unlink_error_does_not_hide_the_first_error(tmp_path):
    link = _undeletable(tmp_path)
    ofb._finish(link, tmp_path, {"run": {"seconds": 1.0, "exit": 2}}, failed=True)
    assert json.loads((tmp_path / "timing.json").read_text())["run"]["exit"] == 2
    assert (link / "keep.txt").exists()


def test_an_unlink_error_is_raised_when_nothing_else_failed(tmp_path):
    link = _undeletable(tmp_path)
    with pytest.raises(OSError):
        ofb._finish(link, tmp_path, {}, failed=False)
    assert (tmp_path / "timing.json").exists()
    assert (link / "keep.txt").exists()


def _junction(tmp_path):
    filings = tmp_path / "filings"
    filings.mkdir()
    link = tmp_path / "link"
    ofb._link(filings, link)
    (tmp_path / "work").mkdir()
    (tmp_path / "work" / "timing.json").mkdir()  # makes the timing write fail
    return link, tmp_path / "work"


def test_a_failed_timing_write_still_removes_the_junction_and_keeps_the_first_error(tmp_path):
    link, work = _junction(tmp_path)
    ofb._finish(link, work, {}, failed=True)  # no raise: the error already in flight stays the first
    assert not link.exists()


def test_a_failed_timing_write_is_raised_when_nothing_else_failed(tmp_path):
    link, work = _junction(tmp_path)
    with pytest.raises(OSError):
        ofb._finish(link, work, {}, failed=False)
    assert not link.exists()
