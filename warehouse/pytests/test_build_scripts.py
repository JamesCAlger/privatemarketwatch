import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import input_pins as ip  # noqa: E402
import record_build as rb  # noqa: E402


def _run(*results, select=None):
    return {"metadata": {"generated_at": "2026-12-18T10:00:00Z"}, "elapsed_time": 60.0,
            "args": {"which": "build", "select": select or []},
            "results": [{"unique_id": u, "status": s, "failures": f} for u, s, f in results]}


def test_passed_tests_are_a_count_and_pinned_counts_are_kept():
    s = rb.summary(_run(("model.w.m", "success", None), ("test.w.clean", "pass", 0), ("test.w.pinned", "pass", 7),
                        ("test.w.bad", "fail", 2)), "abc", {"loader_version": "20"})
    assert s["totals"] == {"model success": 1, "test pass": 2, "test fail": 1}
    assert s["tests"] == [{"test_id": "test.w.bad", "status": "fail", "count": 2},
                          {"test_id": "test.w.pinned", "status": "pass", "count": 7}]


def test_a_selective_build_is_refused():
    assert rb.refuse(_run(select=["int_x+"])) == "not a full build"
    assert rb.refuse(_run()) is None


def test_globs_come_from_the_sources_and_the_models_and_leave_out_the_projects_own_files():
    manifest = {
        "sources": {"s1": {"name": "holdings", "meta": {"external_location": "../data/output/{name}.parquet"}},
                    "s2": {"name": "f", "meta": {"external_location": "read_parquet('data/filed/*/*/f.parquet', x=1)"}},
                    "s3": {"name": "own", "meta": {"external_location": "read_csv('scripts/x.csv')"}}},
        "nodes": {"m1": {"resource_type": "model", "compiled_code": "select * from read_json('../data/a.json')"},
                  "t1": {"resource_type": "test", "compiled_code": "select 1 from read_text('../data/b/*.json')"}}}
    assert ip.globs(manifest) == ["../data/a.json", "../data/b/*.json", "../data/output/holdings.parquet",
                                  "data/filed/*/*/f.parquet"]


def test_pins_see_an_edited_an_added_and_a_removed_file(tmp_path):
    w = tmp_path / "warehouse"
    (tmp_path / "data").mkdir()
    w.mkdir()
    (tmp_path / "data" / "a.csv").write_text("1", encoding="utf-8")
    before = ip.pins(["../data/*.csv"], w)
    assert list(before) == ["../data/a.csv"]
    (tmp_path / "data" / "a.csv").write_text("2", encoding="utf-8")
    (tmp_path / "data" / "b.csv").write_text("1", encoding="utf-8")
    assert ip.difference(before, ip.pins(["../data/*.csv"], w)) == ["changed: ../data/a.csv", "added: ../data/b.csv"]
    assert ip.difference({"../data/z.csv": "0"}, {}) == ["removed: ../data/z.csv"]


# ---- fix round 1 -------------------------------------------------------------------------------------------------------------
import json  # noqa: E402
import os  # noqa: E402

import pytest  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import make_manager_brand_seed as mb  # noqa: E402


def _args(**kw):
    base = {"which": "build", "select": [], "exclude": [], "selector": None, "resource_types": [],
            "exclude_resource_types": [], "empty": False, "vars": {}}
    base.update(kw)
    return base


def _full(*results, **kw):
    run = _run(*results)
    run["args"] = _args(**kw)
    return run


@pytest.mark.parametrize("option", [{"select": ["x"]}, {"exclude": ["x"]}, {"selector": "s"}, {"resource_types": ["model"]},
                                    {"exclude_resource_types": ["seed"]}, {"empty": True}, {"vars": {"ci_fixture": True}},
                                    {"which": "run"}])
def test_every_option_that_makes_a_build_partial_or_different_is_refused(option):
    assert rb.refuse(_full(**option)) is not None
    assert rb.refuse(_full()) is None


def test_a_failed_model_its_skipped_tests_and_a_seed_error_are_listed_with_their_status():
    s = rb.summary(_full(("model.w.bad", "error", None), ("model.w.down", "skipped", None), ("seed.w.sd", "error", None),
                         ("seed.w.fine", "success", None), ("test.w.under_bad", "skipped", None), ("test.w.ok", "pass", 0)),
                   "abc", {})
    assert s["tests"] == [{"test_id": "model.w.bad", "status": "error", "count": 0},
                          {"test_id": "model.w.down", "status": "skipped", "count": 0},
                          {"test_id": "seed.w.sd", "status": "error", "count": 0},
                          {"test_id": "test.w.under_bad", "status": "skipped", "count": 0}]
    only_seed = rb.summary(_full(("seed.w.sd", "error", None)), "abc", {})
    assert only_seed["tests"] == [{"test_id": "seed.w.sd", "status": "error", "count": 0}]
    assert only_seed["totals"] == {"seed error": 1}


def _warehouse(tmp_path, run, readings_age=100):
    w = tmp_path / "warehouse"
    (w / "target").mkdir(parents=True)
    (w / "data" / "readings").mkdir(parents=True)
    (w / "target" / "run_results.json").write_text(json.dumps(run), encoding="utf-8")
    readings = w / "data" / "readings" / "_manifest.json"
    readings.write_text(json.dumps({"loader_version": "1", "inputs": {}, "tables": {}}), encoding="utf-8")
    from datetime import datetime, timezone
    started = datetime(2026, 12, 18, 9, 59, 0, tzinfo=timezone.utc).timestamp()  # generated_at 10:00:00 minus 60 s
    os.utime(readings, (started - readings_age, started - readings_age))
    return w


def test_a_failed_build_is_recorded_and_exits_2_and_a_clean_one_exits_0(tmp_path):
    w = _warehouse(tmp_path, _full(("model.w.bad", "error", None), ("test.w.t", "skipped", None)))
    assert rb.main(w, commit="abc") == 2
    assert len(list((w / "build_history").glob("*.json"))) == 1
    assert rb.main(w, commit="abc") == 1  # the same build is not recorded twice
    w2 = _warehouse(tmp_path / "b", _full(("model.w.m", "success", None), ("test.w.t", "pass", 0)))
    assert rb.main(w2, commit="abc") == 0


def test_a_partial_build_writes_nothing(tmp_path):
    w = _warehouse(tmp_path, _full(select=["x"]))
    assert rb.main(w, commit="abc") == 1
    assert not (w / "build_history").exists()


def test_readings_written_after_the_build_started_are_refused(tmp_path):
    w = _warehouse(tmp_path, _full(("model.w.m", "success", None)), readings_age=-30)  # 30 s after the start
    assert rb.main(w, commit="abc") == 1
    assert not (w / "build_history").exists()
    w2 = _warehouse(tmp_path / "b", _full(("model.w.m", "success", None)), readings_age=30)
    assert rb.main(w2, commit="abc") == 0


def test_loader_inputs_outside_warehouse_are_pinned_even_when_no_pattern_covers_them(tmp_path):
    (tmp_path / "data" / "overrides").mkdir(parents=True)
    (tmp_path / "warehouse").mkdir()
    (tmp_path / "data" / "overrides" / "w.json").write_text("{}", encoding="utf-8")
    (tmp_path / "data" / "scope.json").write_text("{}", encoding="utf-8")
    readings = {"inputs": {"data/overrides/w.json": "h", "data/scope.json": "h", "warehouse/wrappers/a.json": "h"}}
    assert ip.loader_inputs(readings) == ["../data/overrides/w.json", "../data/scope.json"]
    now, counts, added = ip.collect(["../data/overrides/*.json"], readings, tmp_path / "warehouse")
    assert sorted(now) == ["../data/overrides/w.json", "../data/scope.json"]
    assert added == ["../data/scope.json"]
    assert counts == {"../data/overrides/*.json": 1}


def test_a_pattern_or_a_loader_input_that_matches_no_file_is_an_error(tmp_path):
    (tmp_path / "warehouse").mkdir()
    with pytest.raises(ip.PinError, match="matches no file"):
        ip.collect(["../data/none/*.json"], {"inputs": {}}, tmp_path / "warehouse")
    with pytest.raises(ip.PinError, match="matches no file"):
        ip.collect([], {"inputs": {"data/gone.json": "h"}}, tmp_path / "warehouse")


def test_an_enabled_model_or_test_with_no_compiled_code_is_named_and_seeds_and_disabled_nodes_are_not():
    manifest = {"nodes": {
        "model.w.a": {"resource_type": "model", "config": {"enabled": True}, "compiled_code": "select 1"},
        "model.w.b": {"resource_type": "model", "config": {"enabled": True}},
        "test.w.c": {"resource_type": "test", "config": {"enabled": True}, "compiled_code": ""},
        "test.w.d": {"resource_type": "test", "config": {"enabled": False}},
        "seed.w.e": {"resource_type": "seed", "config": {"enabled": True}}}}
    assert ip.without_code(manifest) == ["model.w.b", "test.w.c"]


def test_the_manager_brand_comparison_names_each_differing_cik():
    wanted = [("0000000001", "A"), ("0000000002", "B"), ("0000000003", "C")]
    assert mb.differences(wanted, list(wanted)) == []
    seed = [("0000000001", "A"), ("0000000002", "X"), ("0000000004", "D")]
    assert mb.differences(wanted, seed) == ["only in the mapping: 0000000003 'C'", "only in the seed: 0000000004 'D'",
                                            "brand differs: 0000000002 mapping 'B' seed 'X'"]


def test_a_failing_test_that_is_gone_is_removed():
    previous = {"tests": [{"test_id": "test.w.gone", "status": "fail", "count": 2},
                          {"test_id": "test.w.still", "status": "fail", "count": 1}]}
    run = _run(("test.w.still", "fail", 1), ("model.w.m", "success", None))
    assert rb.removed(run, previous) == ["test.w.gone"]
    assert rb.removed(run, None) == []
    assert rb.summary(run, "abc", {}, previous)["removed"] == ["test.w.gone"]
