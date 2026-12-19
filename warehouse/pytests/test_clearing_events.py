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


# ---- fix round 1 ----
import datetime  # noqa: E402
import os  # noqa: E402
import subprocess  # noqa: E402
import threading  # noqa: E402
import time  # noqa: E402

import duckdb  # noqa: E402

WAREHOUSE = Path(__file__).resolve().parents[1]
_T = dict(started_at="2026-12-18T10:00:00Z", ended_at="2026-12-18T10:00:01Z")


def _w(d, **kw):
    base = dict(batch_id="b1", segment="gate", outcome="ok", **_T)
    base.update(kw)
    return events.write_event(d, **base)


def test_many_writers_lose_no_row_and_leave_no_bad_line(tmp_path):
    errors = []

    def work(k):
        try:
            for i in range(60):
                _w(tmp_path, name="t%d_%d" % (k, i))
        except Exception as e:  # noqa: BLE001
            errors.append(repr(e))

    threads = [threading.Thread(target=work, args=(k,)) for k in range(3)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert errors == []
    rows, bad = events.read_events_report(tmp_path)
    assert len(rows) == 180 and bad == []


def test_a_permission_error_on_lock_creation_is_retried(tmp_path, monkeypatch):
    real, state = os.open, {"n": 0}

    def flaky(path, flags, *a, **k):
        if str(path).endswith(".lock") and state["n"] < 2:
            state["n"] += 1
            raise PermissionError(13, "delete pending")
        return real(path, flags, *a, **k)

    monkeypatch.setattr(events.os, "open", flaky)
    _w(tmp_path, name="x")
    assert state["n"] == 2 and len(events.read_events(tmp_path)) == 1


def _dead_pid():
    p = subprocess.Popen([sys.executable, "-c", "pass"])
    p.wait()
    return p.pid


def test_a_stale_lock_of_a_dead_writer_is_taken_over_and_recorded(tmp_path):
    (tmp_path / "events.jsonl.lock").write_text(json.dumps({"pid": _dead_pid(), "created": time.time() - 3600}), encoding="ascii")
    _w(tmp_path, name="after_crash")
    assert [r["name"] for r in events.read_events(tmp_path)] == ["after_crash"]
    take = (tmp_path / "events.jsonl.takeovers").read_text(encoding="ascii").splitlines()
    assert len(take) == 1 and json.loads(take[0])["old_pid"] is not None
    assert not (tmp_path / "events.jsonl.lock").exists()


def test_an_old_lock_of_a_live_writer_is_not_taken(tmp_path, monkeypatch):
    monkeypatch.setattr(events, "_LOCK_WAIT", 0.3)
    (tmp_path / "events.jsonl.lock").write_text(json.dumps({"pid": os.getpid(), "created": time.time() - 3600}), encoding="ascii")
    with pytest.raises(ValueError, match="held"):
        _w(tmp_path, name="x")
    assert events.read_events(tmp_path) == []


def test_a_young_lock_of_a_dead_writer_is_not_taken(tmp_path, monkeypatch):
    monkeypatch.setattr(events, "_LOCK_WAIT", 0.3)
    (tmp_path / "events.jsonl.lock").write_text(json.dumps({"pid": _dead_pid(), "created": time.time()}), encoding="ascii")
    with pytest.raises(ValueError, match="held"):
        _w(tmp_path, name="x")


def test_a_partial_last_line_is_terminated_before_the_next_append(tmp_path):
    good = _w(tmp_path, name="one")
    with open(tmp_path / "events.jsonl", "ab") as f:
        f.write(b'{"batch_id": "b1", "seg')
    _w(tmp_path, name="two")
    rows, bad = events.read_events_report(tmp_path)
    assert [r["name"] for r in rows] == ["one", "two"] and bad == [2]
    assert events.read_events(tmp_path) == rows
    assert rows[0] == good


def test_read_events_does_not_raise_on_garbage(tmp_path):
    _w(tmp_path, name="one")
    with open(tmp_path / "events.jsonl", "ab") as f:
        f.write(b"not json\n[1, 2]\n\xff\xfe\n")
    rows, bad = events.read_events_report(tmp_path)
    assert len(rows) == 1 and bad == [2, 3, 4]


def test_the_original_exception_survives_a_failed_error_row(tmp_path):
    with pytest.raises(RuntimeError, match="orig") as info:
        with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
            ev["cost_usd"] = -1.0
            raise RuntimeError("orig")
    assert any("event" in n for n in getattr(info.value, "__notes__", []))


def test_extra_keys_that_clash_with_named_arguments_are_refused_at_once(tmp_path):
    with pytest.raises(ValueError, match="batch_id"):
        with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
            ev["batch_id"] = "other"
    for key in ("segment", "name", "started_at", "ended_at", "event_id", "seconds_working"):
        with pytest.raises(ValueError, match=key):
            with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
                ev[key] = "x"


def test_a_caller_set_error_outcome_keeps_its_class_and_detail(tmp_path):
    with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
        ev["outcome"] = "error"
        ev["error_class"] = "usage_limit"
        ev["error_detail"] = "limit reached"
    rows = events.read_events(tmp_path)
    assert len(rows) == 1
    assert rows[0]["outcome"] == "error"
    assert rows[0]["error_class"] == "usage_limit"
    assert rows[0]["error_detail"] == "limit reached"


def test_a_caller_set_error_class_with_a_non_error_outcome_is_refused(tmp_path):
    with pytest.raises(ValueError, match="error_class"):
        with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
            ev["outcome"] = "ok"
            ev["error_class"] = "timeout"


def test_dict_or_update_and_ior_go_through_the_clash_check(tmp_path):
    with pytest.raises(ValueError, match="batch_id"):
        with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
            ev |= {"batch_id": "other"}
    with pytest.raises(ValueError, match="unknown field"):
        with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
            ev.update({"no_such_field": 1})
    with pytest.raises(ValueError, match="segment"):
        with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
            ev.update(segment="x")


def test_a_wall_clock_that_steps_back_does_not_lose_the_row(tmp_path, monkeypatch):
    base = datetime.datetime(2026, 12, 18, 10, 0, 0, tzinfo=datetime.timezone.utc)
    seq = iter([base, base - datetime.timedelta(hours=1), base - datetime.timedelta(hours=2)])
    monkeypatch.setattr(events, "_wall", lambda: next(seq))
    with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
        ev["outcome"] = "ok"
        time.sleep(0.02)
    (row,) = events.read_events(tmp_path)
    assert row["ended_at"] >= row["started_at"] and row["seconds_working"] >= 0.015


def test_waiting_longer_than_the_elapsed_time_is_refused(tmp_path):
    with pytest.raises(ValueError, match="seconds_waiting"):
        _w(tmp_path, seconds_waiting=5.0)
    with pytest.raises(ValueError, match="seconds_waiting"):
        with events.segment(tmp_path, batch_id="b1", segment="gate") as ev:
            ev["outcome"] = "ok"
            ev["seconds_waiting"] = 5.0


def test_waiting_not_measured_is_null_and_measured_zero_is_zero(tmp_path):
    a = _w(tmp_path, name="a")
    b = _w(tmp_path, name="b", seconds_waiting=0.0)
    assert a["seconds_waiting"] is None and b["seconds_waiting"] == 0.0 and a["seconds_working"] == 1.0


@pytest.mark.parametrize("extra", [
    {"gen_ai.usage.input_tokens": -1}, {"gen_ai.usage.output_tokens": "5"}, {"usage.cache_read_input_tokens": 1.5},
    {"usage.cache_creation_input_tokens": True}, {"cost_usd": -0.01}, {"cost_usd": "0.05", "gen_ai.response.model": "m"},
    {"cost_usd": float("nan"), "gen_ai.response.model": "m"}, {"cost_usd": 0.05}])
def test_bad_token_and_cost_values_are_refused(tmp_path, extra):
    with pytest.raises(ValueError):
        _w(tmp_path, **extra)


def test_cost_with_a_served_model_is_accepted(tmp_path):
    row = _w(tmp_path, cost_usd=0.05, **{"gen_ai.response.model": "m", "gen_ai.usage.input_tokens": 10})
    assert row["cost_usd"] == 0.05


@pytest.mark.parametrize("bad", ["CON", "nul", "Com1", "lpt9", "aux.txt", "x:con", "a.", "..", "."])
def test_windows_reserved_names_and_trailing_dots_are_refused(bad):
    if bad == "x:con":
        assert runs.finding_dir_name(bad) == "x__con"  # not reserved as a whole
        return
    with pytest.raises(ValueError):
        runs.finding_dir_name(bad)
    with pytest.raises(ValueError):
        runs.batch_dir(bad)


def _view_sql(name, folder):
    import jinja2
    macro = (WAREHOUSE / "macros" / "clearing_event_source.sql").read_text(encoding="ascii")
    body = (WAREHOUSE / "models" / "ledger" / (name + ".sql")).read_text(encoding="ascii")
    env = jinja2.Environment()
    return env.from_string(macro + body).render(var=lambda k, d=None: Path(folder).as_posix() if k == "clearing_events_dir" else d,
                                                config=lambda **k: "", ref=lambda n: n)


def test_the_view_tolerates_a_broken_line_and_counts_it(tmp_path):
    _w(tmp_path / "b1", name="one")
    _w(tmp_path / "b1", name="two")
    with open(tmp_path / "b1" / "events.jsonl", "ab") as f:
        f.write(b'{"batch_id": "b1", "seg')
    _w(tmp_path / "b1", name="three")
    _w(tmp_path / "b2", name="clean")
    con = duckdb.connect()
    n = con.sql("select count(*) from (%s)" % _view_sql("clearing_event", tmp_path)).fetchone()[0]
    assert n == 4
    rows = con.sql(_view_sql("clearing_event_bad_line", tmp_path) + " order by raw.lines desc").fetchall()
    assert [(r[1], r[2], r[3]) for r in rows] == [(4, 3, 1), (1, 1, 0)]


def test_the_view_reads_nulls_and_models_in_the_right_columns(tmp_path):
    _w(tmp_path / "b1", name="n", seconds_waiting=0.0, cost_usd=0.5,
       **{"gen_ai.response.model": "served", "gen_ai.request.model": "asked", "gen_ai.usage.input_tokens": 7,
          "gen_ai.usage.output_tokens": 3})
    _w(tmp_path / "b1", name="m")
    con = duckdb.connect()
    got = con.sql("select name, seconds_waiting, model_served, model_requested, input_tokens, output_tokens from (%s) order by name"
                               % _view_sql("clearing_event", tmp_path)).fetchall()
    assert got == [("m", None, None, None, None, None), ("n", 0.0, "served", "asked", 7, 3)]


def test_many_processes_lose_no_row_and_corrupt_none(tmp_path):
    script = tmp_path / "writer.py"
    script.write_text(
        "import sys\n"
        "sys.path.insert(0, %r)\n"
        "from clearing import events\n"
        "k = sys.argv[2]\n"
        "for i in range(40):\n"
        "    events.write_event(sys.argv[1], batch_id='b1', segment='gate', outcome='ok', name='p%%s_%%d' %% (k, i),\n"
        "                       started_at='2026-12-18T10:00:00Z', ended_at='2026-12-18T10:00:01Z')\n"
        % str(WAREHOUSE / "scripts"), encoding="ascii")
    d = tmp_path / "b1"
    procs = [subprocess.Popen([sys.executable, str(script), str(d), str(k)]) for k in range(4)]
    codes = [p.wait(timeout=120) for p in procs]
    assert codes == [0, 0, 0, 0]
    rows, bad = events.read_events_report(d)
    assert bad == [] and len(rows) == 160
    assert {r["name"] for r in rows} == {"p%d_%d" % (k, i) for k in range(4) for i in range(40)}
    assert all(r["event_id"] == events._event_id(r) and set(r) == set(events.FIELDS) for r in rows)
    assert not (d / "events.jsonl.lock").exists()


@pytest.mark.parametrize("later_first", [True, False])
def test_the_finding_summary_breaks_ties_on_ended_at_by_attempt_then_event_id(tmp_path, later_first):
    # two events of one finding end at the same moment: the later attempt is the last event, whatever the file order
    rows = [dict(attempt=2, segment="trial_build", outcome="error", error_class="timeout"),
            dict(attempt=1, segment="gate", outcome="pass")]
    for r in (rows if later_first else rows[::-1]):
        _w(tmp_path / "b1", finding_id="c:t", **r)
    inner = _view_sql("clearing_event", tmp_path)
    import jinja2
    body = (WAREHOUSE / "models" / "ledger" / "clearing_event_finding_summary.sql").read_text(encoding="ascii")
    sql = jinja2.Environment().from_string(body).render(var=lambda k, d=None: d, config=lambda **k: "",
                                                         ref=lambda n: "(%s)" % inner)
    con = duckdb.connect()
    got = con.sql("select last_segment, last_outcome, attempts from (%s)" % sql).fetchall()
    assert got == [("trial_build", "error", 2)]




def test_the_fixture_build_fails_when_the_event_test_did_not_run(tmp_path):
    sys.path.insert(0, str(WAREHOUSE / "ci"))
    import run_fixture_build as rfb
    uid = "test.warehouse.ci_fixture_expected_clearing_events"
    assert uid in rfb.MUST_RUN
    ok, gone, failed = tmp_path / "ok.json", tmp_path / "gone.json", tmp_path / "failed.json"
    ok.write_text(json.dumps({"results": [{"unique_id": uid, "status": "pass"}]}))
    gone.write_text(json.dumps({"results": [{"unique_id": "test.warehouse.other", "status": "pass"}]}))
    failed.write_text(json.dumps({"results": [{"unique_id": uid, "status": "fail"}]}))
    rfb.assert_tests_ran(ok)
    for p in (gone, failed):
        with pytest.raises(SystemExit):
            rfb.assert_tests_ran(p)
