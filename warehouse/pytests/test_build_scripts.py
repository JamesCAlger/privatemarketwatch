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
