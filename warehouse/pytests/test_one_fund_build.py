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


def _recorded_build(tmp_path, monkeypatch, extra):
    """Runs ofb.main with _run recording each command (no process starts) and returns {step name: command}."""
    (tmp_path / "wh" / "data" / "filed" / "cik=0000000001").mkdir(parents=True)
    monkeypatch.setattr(ofb, "WAREHOUSE", tmp_path / "wh")
    monkeypatch.setattr(ofb, "_link", lambda source, target: None)
    monkeypatch.setattr(ofb, "_unlink", lambda target: None)
    work = tmp_path / "w"
    seen = {}

    def run(name, cmd, cwd, env, timing, may_fail=False):
        seen[name] = [str(c) for c in cmd]
        timing[name] = {"seconds": 0.0, "exit": 0}
        if name == "test":
            (work / "target_test").mkdir()
            (work / "target_test" / "run_results.json").write_text("{}")

    monkeypatch.setattr(ofb, "_run", run)
    assert ofb.main(["--cik", "0000000001", "--work", str(work)] + extra) == 0
    return seen


def _vars(cmd):
    return json.loads(cmd[cmd.index("--vars") + 1])


def test_input_folders_go_to_the_loader_and_to_dbt(tmp_path, monkeypatch):
    c, r = tmp_path / "c", tmp_path / "r"
    c.mkdir()
    r.mkdir()
    seen = _recorded_build(tmp_path, monkeypatch, ["--corrections-dir", str(c), "--wrappers-dir", str(r)])
    load = seen["load"]
    assert load[load.index("--corrections") + 1] == str(c.resolve())
    assert load[load.index("--wrappers") + 1] == str(r.resolve())
    for step in ("seed", "run", "test"):
        v = _vars(seen[step])
        assert (v["corrections_dir"], v["wrappers_dir"]) == (c.resolve().as_posix(), r.resolve().as_posix())


def test_without_input_folders_nothing_changes(tmp_path, monkeypatch):
    seen = _recorded_build(tmp_path, monkeypatch, [])
    assert "--corrections" not in seen["load"] and "--wrappers" not in seen["load"]
    for step in ("seed", "run", "test"):
        assert not {"corrections_dir", "wrappers_dir"} & set(_vars(seen[step]))


def test_a_missing_input_folder_is_refused(tmp_path, monkeypatch):
    with pytest.raises(SystemExit, match="not a folder"):
        _recorded_build(tmp_path, monkeypatch, ["--corrections-dir", str(tmp_path / "nope")])
