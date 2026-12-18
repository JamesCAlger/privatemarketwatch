import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import events, runs  # noqa: E402


def test_one_line_per_event_with_working_and_waiting_time_apart(tmp_path):
    with events.segment(tmp_path, batch_id="b1", segment="gate", name="F3", cik="0000000001", finding_id="c:x",
                        attempt=1) as ev:
        ev["outcome"] = "pass"
        ev["seconds_waiting"] = 0.0
    (line,) = events.read_events(tmp_path)
    assert line["segment"] == "gate" and line["name"] == "F3" and line["outcome"] == "pass"
    assert line["seconds_working"] >= 0 and line["error_class"] is None
    assert line["gen_ai.usage.input_tokens"] is None and line["cost_usd"] is None
    assert (tmp_path / "events.jsonl").read_text(encoding="ascii").count("\n") == 1


def test_an_exception_is_an_error_row_with_its_class_and_is_raised(tmp_path):
    with pytest.raises(events.ClearingError):
        with events.segment(tmp_path, batch_id="b1", segment="trial_build", cik="0000000001", finding_id="c:x", attempt=1):
            raise events.ClearingError("build_failed", "run exit 2")
    (line,) = events.read_events(tmp_path)
    assert (line["outcome"], line["error_class"]) == ("error", "build_failed")


def test_bad_rows_are_refused(tmp_path):
    with pytest.raises(ValueError, match="segment"):
        events.write_event(tmp_path, batch_id="b1", segment="nap", outcome="ok", started_at="2026-12-18T10:00:00Z",
                           ended_at="2026-12-18T10:00:01Z")
    with pytest.raises(ValueError, match="error_class"):
        events.write_event(tmp_path, batch_id="b1", segment="gate", outcome="fail", error_class="timeout",
                           started_at="2026-12-18T10:00:00Z", ended_at="2026-12-18T10:00:01Z")
    with pytest.raises(ValueError, match="unknown"):
        events.write_event(tmp_path, batch_id="b1", segment="gate", outcome="ok", tokens=5,
                           started_at="2026-12-18T10:00:00Z", ended_at="2026-12-18T10:00:01Z")


def test_missing_lists_the_segments_without_a_row(tmp_path):
    events.write_event(tmp_path, batch_id="b1", segment="gate", name="F1", finding_id="c:x", attempt=1, outcome="pass",
                       started_at="2026-12-18T10:00:00Z", ended_at="2026-12-18T10:00:01Z")
    rows = events.read_events(tmp_path)
    assert events.missing(rows, [("gate", "F1", "c:x", 1), ("gate", "F2", "c:x", 1)]) == [("gate", "F2", "c:x", 1)]


def test_finding_folder_names_have_no_colon():
    assert runs.finding_dir_name("int_rate_bound_finding:ab12") == "int_rate_bound_finding__ab12"
    with pytest.raises(ValueError):
        runs.finding_dir_name("x:../y")
