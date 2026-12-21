"""Harness checks for the judge test (slice 7 Part 2 spec 3.3, plan Task 12): scoring with fake judges, the error file, the
independent recount, and the guards that keep a harness bug from flattering the judges. No model is called."""
import copy
import hashlib
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import events, scoring  # noqa: E402

JUDGES = ("a", "b")
CASES = [
    {"case_id": "r1", "split": "train", "truth": "right", "origin": "owner_confirmed", "kind": "fix"},
    {"case_id": "r2", "split": "test", "truth": "right", "origin": "owner_confirmed", "kind": "close"},
    {"case_id": "w1", "split": "train", "truth": "wrong", "origin": "planted", "kind": "fix"},
    {"case_id": "w2", "split": "train", "truth": "wrong", "origin": "planted", "kind": "close"},
    {"case_id": "w3", "split": "test", "truth": "wrong", "origin": "planted", "kind": "fix"},
    {"case_id": "w4", "split": "test", "truth": "wrong", "origin": "real_past_mistake", "kind": "close"},
]
KEY = {c["case_id"]: c["truth"] for c in CASES}


def reply(answer):
    return json.dumps({"answer": answer, "cited_text": "x"})


def always_agree(case):
    return reply("agree")


def always_disagree(case):
    return reply("disagree")


def answer_key(case):
    return reply("agree" if KEY[case["case_id"]] == "right" else "disagree")


def times_out(case):
    raise TimeoutError("judge did not answer")


def unreadable(case):
    return "I think it is fine"


# --- the five checks of spec 3.3 (brief, verbatim but for the read_text encoding) --------------------------------------------

def test_a_judge_that_always_agrees_accepts_every_wrong_case(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": always_agree, "b": always_agree}, runs=5), runs=5, expected_judges=JUDGES)
    for split in ("train", "test"):
        assert s[split]["wrong_accepted"] == s[split]["wrong_runs"] > 0


def test_a_judge_that_always_disagrees_refuses_every_right_case(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": always_disagree, "b": always_agree}, runs=5), runs=5, expected_judges=JUDGES)
    for split in ("train", "test"):
        assert s[split]["right_refused"] == s[split]["right_runs"] > 0


def test_the_answer_key_scores_perfectly(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": answer_key, "b": answer_key}, runs=5), runs=5, expected_judges=JUDGES)
    for split in ("train", "test"):
        assert s[split]["wrong_accepted"] == 0 and s[split]["right_refused"] == 0


@pytest.mark.parametrize("bad, error_class", [(times_out, "timeout"), (unreadable, "unreadable_answer")])
def test_a_failing_judge_lands_in_the_error_file_never_in_the_scores(tmp_path, bad, error_class):
    raw = scoring.run_judges(CASES, {"a": bad, "b": answer_key}, runs=5)
    s = scoring.write(tmp_path, CASES, raw, runs=5, expected_judges=JUDGES)
    errors = [json.loads(l) for l in (tmp_path / "errors.jsonl").read_text(encoding="utf-8").splitlines()]
    assert len(errors) == 30 and {e["error_class"] for e in errors} == {error_class}
    for split in ("train", "test"):
        assert s[split]["wrong_runs"] == s[split]["right_runs"] == s[split]["cannot_tell"] == 0
        assert s[split]["unscored"] > 0


def test_the_reported_numbers_equal_a_recount_from_the_raw_rows(tmp_path):
    raw = scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=5)
    s = scoring.write(tmp_path, CASES, raw, runs=5, expected_judges=JUDGES)
    again = scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=5, expected_judges=JUDGES)
    for split in ("train", "test"):
        assert again[split] == {k: v for k, v in s[split].items() if k in again[split]}
        assert set(again[split]) == set(scoring.METRICS) | {"wrong_accepted_upper", "by_origin"}


def test_real_past_mistakes_are_reported_apart(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": always_agree, "b": always_agree}, runs=1), runs=1, expected_judges=JUDGES)
    assert s["test"]["by_origin"]["real_past_mistake"]["wrong_accepted"] == 1


# --- exact counts ----------------------------------------------------------------------------------------------------------

def test_counts_are_exact_for_known_judges(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=5), runs=5, expected_judges=JUDGES)
    # train: 1 right, 2 wrong; test: 1 right, 2 wrong. a refuses every wrong case; b accepts all; they differ on wrong cases.
    assert s["train"] == {**s["train"], "wrong_runs": 10, "wrong_accepted": 0, "right_runs": 5, "right_refused": 0,
                          "cannot_tell": 0, "disagreements": 10, "unscored": 0}
    assert s["test"]["by_origin"]["planted"]["wrong_runs"] == 5
    assert s["test"]["by_origin"]["real_past_mistake"]["wrong_runs"] == 5
    assert s["test"]["by_origin"]["owner_confirmed"]["right_runs"] == 5
    assert s["usable"] is True and s["incomplete"] == []


def test_cannot_tell_is_counted_and_never_accepted(tmp_path):
    def unsure(case):
        return reply("cannot_tell")
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": unsure, "b": always_agree}, runs=2), runs=2, expected_judges=JUDGES)
    for split in ("train", "test"):
        assert s[split]["wrong_accepted"] == 0 and s[split]["right_refused"] == s[split]["right_runs"] == 2
        assert s[split]["cannot_tell"] == 6


def test_one_errored_judge_on_one_run_drops_only_that_case_run(tmp_path):
    def flaky(case):
        if case["case_id"] == "w1":
            raise events.ClearingError("usage_limit", "paused")
        return reply("agree")
    raw = scoring.run_judges(CASES, {"a": flaky, "b": always_agree}, runs=3)
    s = scoring.write(tmp_path, CASES, raw, runs=3, expected_judges=JUDGES)
    assert s["train"]["unscored"] == 3 and s["train"]["wrong_runs"] == 3 and s["train"]["wrong_accepted"] == 3
    errors = [json.loads(l) for l in (tmp_path / "errors.jsonl").read_text(encoding="utf-8").splitlines()]
    assert {(e["case_id"], e["error_class"]) for e in errors} == {("w1", "usage_limit")}


# --- run_judges ------------------------------------------------------------------------------------------------------------

def test_run_judges_gives_one_row_per_case_judge_run_with_exactly_one_of_answer_and_error():
    raw = scoring.run_judges(CASES, {"a": times_out, "b": answer_key}, runs=2)
    assert len(raw) == len(CASES) * 2 * 2
    assert len({(r["case_id"], r["judge"], r["run"]) for r in raw}) == len(raw)
    for r in raw:
        assert set(r) == set(scoring.RAW_KEYS)
        assert (r["answer"] is None) != (r["error_class"] is None)


@pytest.mark.parametrize("judge, error_class", [
    (lambda c: (_ for _ in ()).throw(events.ClearingError("model_mismatch", "served another")), "model_mismatch"),
    (lambda c: (_ for _ in ()).throw(events.ClearingError("not_a_class")), "exception"),
    (lambda c: (_ for _ in ()).throw(RuntimeError("boom")), "exception"),
    (lambda c: None, "unreadable_answer"),
    (lambda c: json.dumps({"answer": "agree"}), "unreadable_answer"),
    (lambda c: json.dumps({"answer": "agree", "cited_text": "x", "why": "y"}), "unreadable_answer"),
    (lambda c: json.dumps({"answer": "yes", "cited_text": "x"}), "unreadable_answer"),
    (lambda c: '{"answer": "agree", "answer": "disagree", "cited_text": "x"}', "unreadable_answer"),
])
def test_no_exception_escapes_run_judges(judge, error_class):
    (row,) = scoring.run_judges(CASES[:1], {"a": judge}, runs=1)
    assert row["answer"] is None and row["error_class"] == error_class


def test_parse_answer():
    assert scoring.parse_answer(' {"answer": "cannot_tell", "cited_text": ""} ') == {"answer": "cannot_tell", "cited_text": ""}
    for text in ("", "agree", "[]", '{"answer": "agree", "cited_text": 3}', '{"answer": NaN, "cited_text": "x"}'):
        with pytest.raises(events.ClearingError) as exc:
            scoring.parse_answer(text)
        assert exc.value.error_class == "unreadable_answer"


def test_a_judge_sees_neither_truth_nor_split_nor_origin():
    seen = []

    def nosy(case):
        seen.append(copy.deepcopy(case))
        return reply("agree")
    cases = [dict(c, folder="x", secret="y") for c in CASES]
    scoring.run_judges(cases, {"a": nosy}, runs=1)
    assert len(seen) == len(CASES)
    for case in seen:
        assert set(case) <= set(scoring.JUDGE_VIEW_KEYS)
        for key in ("truth", "split", "origin", "secret"):
            assert key not in case


def test_judges_do_not_see_each_other():
    seen = {"a": [], "b": []}

    def recorder(name, answer):
        def judge(case):
            seen[name].append(case)
            case["scribble"] = name   # a judge that writes on its copy must not reach the other judge
            return reply(answer)
        return judge
    scoring.run_judges(CASES, {"a": recorder("a", "disagree"), "b": recorder("b", "agree")}, runs=2)
    for a_case, b_case in zip(seen["a"], seen["b"]):
        assert a_case is not b_case
        assert b_case["scribble"] == "b" and "disagree" not in json.dumps(b_case)
        assert {k: v for k, v in a_case.items() if k != "scribble"} == {k: v for k, v in b_case.items() if k != "scribble"}


def test_the_input_cases_are_not_changed():
    cases = copy.deepcopy(CASES)
    scoring.run_judges(cases, {"a": always_agree}, runs=1)
    assert cases == CASES


def test_non_ascii_cited_text_round_trips(tmp_path):
    text = "Soci\u00e9t\u00e9 G\u00e9n\u00e9rale \u2013 S+450"

    def judge(case):
        return json.dumps({"answer": "agree", "cited_text": text}, ensure_ascii=False)
    scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": judge}, runs=1), runs=1, expected_judges=("a",))
    data = (tmp_path / "raw.jsonl").read_bytes()
    assert data.isascii()
    assert {json.loads(l)["cited_text"] for l in data.decode("ascii").splitlines()} == {text}


# --- refusals: never counted, never dropped ---------------------------------------------------------------------------------

def _raw():
    return scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=2)


def _write_raw(path, rows):
    path.write_text("".join(json.dumps(r) + "\n" for r in rows), encoding="utf-8")


@pytest.mark.parametrize("mutate", [
    lambda rows: rows[0].update(case_id="zz"),
    lambda rows: rows[0].update(answer="maybe"),
    lambda rows: rows[0].update(error_class="timeout"),
    lambda rows: rows[0].update(answer=None),
    lambda rows: rows[0].update(answer=None, error_class="not_a_class"),
    lambda rows: rows.append(dict(rows[0])),
    lambda rows: rows[0].update(run=0),
    lambda rows: rows[0].update(run=True),
    lambda rows: rows[0].update(judge=""),
    lambda rows: rows[0].pop("cited_text"),
])
def test_a_bad_raw_row_is_refused_by_score_write_and_recompute(tmp_path, mutate):
    rows = _raw()
    mutate(rows)
    with pytest.raises(ValueError):
        scoring.score(CASES, rows, runs=2, expected_judges=JUDGES)
    with pytest.raises(ValueError):
        scoring.write(tmp_path / "w", CASES, rows, runs=2, expected_judges=JUDGES)
    assert not (tmp_path / "w" / "raw.jsonl").exists()
    _write_raw(tmp_path / "raw.jsonl", rows)
    with pytest.raises(ValueError):
        scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=2, expected_judges=JUDGES)


@pytest.mark.parametrize("key, value", [("split", "dev"), ("truth", "maybe"), ("origin", "guess"), ("kind", "both"),
                                        ("case_id", "")])
def test_a_bad_case_is_refused_by_score_write_and_recompute(tmp_path, key, value):
    rows = _raw()
    cases = copy.deepcopy(CASES)
    cases[0][key] = value
    with pytest.raises(ValueError):
        scoring.score(cases, rows, runs=2, expected_judges=JUDGES)
    with pytest.raises(ValueError):
        scoring.write(tmp_path / "w", cases, rows, runs=2, expected_judges=JUDGES)
    _write_raw(tmp_path / "raw.jsonl", rows)
    with pytest.raises(ValueError):
        scoring.recompute(tmp_path / "raw.jsonl", cases, runs=2, expected_judges=JUDGES)


def test_a_duplicate_case_id_is_refused(tmp_path):
    cases = CASES + [dict(CASES[0])]
    with pytest.raises(ValueError):
        scoring.score(cases, _raw(), runs=2, expected_judges=JUDGES)
    _write_raw(tmp_path / "raw.jsonl", _raw())
    with pytest.raises(ValueError):
        scoring.recompute(tmp_path / "raw.jsonl", cases, runs=2, expected_judges=JUDGES)


@pytest.mark.parametrize("broken", ['{"case_id": "r1"', "not json", "", "[1, 2]"])
def test_recompute_raises_on_a_broken_line(tmp_path, broken):
    rows = _raw()
    lines = [json.dumps(r) for r in rows]
    lines.insert(3, broken)
    (tmp_path / "raw.jsonl").write_text("\n".join(lines) + "\n", encoding="utf-8")
    with pytest.raises(ValueError):
        scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=2, expected_judges=JUDGES)


def test_recompute_raises_on_a_last_line_without_its_end(tmp_path):
    rows = _raw()
    (tmp_path / "raw.jsonl").write_text("\n".join(json.dumps(r) for r in rows), encoding="utf-8")
    with pytest.raises(ValueError):
        scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=2, expected_judges=JUDGES)


def test_write_refuses_to_overwrite_a_record(tmp_path):
    scoring.write(tmp_path, CASES, _raw(), runs=2, expected_judges=JUDGES)
    with pytest.raises(ValueError):
        scoring.write(tmp_path, CASES, _raw(), runs=2, expected_judges=JUDGES)


# --- a missing row is incomplete, never accepted -----------------------------------------------------------------------------

def test_missing_entire_judge_cannot_turn_disagreement_into_acceptance(tmp_path):
    rows = scoring.run_judges(CASES, {"a": always_agree, "b": always_disagree}, runs=1)
    assert scoring.score(CASES, rows, runs=1, expected_judges=JUDGES)["test"]["wrong_accepted"] == 0
    remaining = [r for r in rows if r["judge"] == "a"]
    _cannot_score_or_write_or_recompute(tmp_path, remaining, 1)
    # Even a self-consistent single-judge record fails verification for the planned pair.
    scoring.write(tmp_path / "single", CASES, remaining, runs=1, expected_judges=("a",))
    assert any("expected judges" in p for p in scoring.verify(tmp_path / "single", CASES, expected_judges=JUDGES))


@pytest.mark.parametrize("names", [None, [], "ab", ["a", "b", "a"], ["a", []], [" "], ["a"], ["a", "c"]])
def test_invalid_or_mismatched_judges_are_refused(tmp_path, names):
    rows = _raw()
    _write_raw(tmp_path / "raw.jsonl", rows)
    with pytest.raises(ValueError, match="judge"):
        scoring.score(CASES, rows, runs=2, expected_judges=names)
    with pytest.raises(ValueError, match="judge"):
        scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=2, expected_judges=names)


def test_a_missing_judge_row_is_unscored_and_listed_never_accepted(tmp_path):
    rows = scoring.run_judges(CASES, {"a": always_agree, "b": always_agree}, runs=2)
    rows = [r for r in rows if not (r["case_id"] == "w1" and r["judge"] == "b" and r["run"] == 2)]
    s = scoring.write(tmp_path, CASES, rows, runs=2, expected_judges=JUDGES)
    assert s["train"]["wrong_runs"] == 3 and s["train"]["wrong_accepted"] == 3 and s["train"]["unscored"] == 1
    assert s["incomplete"] == [{"case_id": "w1", "run": 2, "missing_judges": ["b"]}]
    again = scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=2, expected_judges=JUDGES)
    assert again["train"]["wrong_accepted"] == 3
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []


def test_a_case_with_no_row_at_all_is_incomplete(tmp_path):
    rows = [r for r in _raw() if r["case_id"] != "w4"]
    s = scoring.write(tmp_path, CASES, rows, runs=2, expected_judges=JUDGES)
    assert {(i["case_id"], i["run"]) for i in s["incomplete"]} == {("w4", 1), ("w4", 2)}
    assert s["test"]["by_origin"]["real_past_mistake"]["wrong_runs"] == 0
    assert s["test"]["by_origin"]["real_past_mistake"]["unscored"] == 2


def test_errors_on_wrong_cases_only_are_visible_as_wrong_unscored(tmp_path):
    """A judge that errors on wrong cases lowers wrong_accepted without judging better; wrong_unscored shows it."""
    def dodges(case):
        if case["case_id"] in ("w1", "w3"):
            raise TimeoutError("long material")
        return reply("agree")
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": dodges, "b": always_agree}, runs=2), runs=2, expected_judges=JUDGES)
    assert s["train"]["wrong_accepted"] == 2 and s["train"]["wrong_runs"] == 2
    assert s["train"]["wrong_unscored"] == 2 and s["train"]["right_unscored"] == 0
    assert s["test"]["by_origin"]["planted"]["wrong_unscored"] == 2
    assert s["test"]["by_origin"]["real_past_mistake"]["wrong_unscored"] == 0


def test_no_rows_at_all_is_refused():
    with pytest.raises(ValueError):
        scoring.score(CASES, [], runs=1, expected_judges=JUDGES)


# --- usable ------------------------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("bad", [times_out, unreadable])
def test_a_run_where_a_judge_always_errored_is_not_usable(tmp_path, bad):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": bad, "b": answer_key}, runs=5), runs=5, expected_judges=JUDGES)
    for split in ("train", "test"):
        assert s[split]["wrong_accepted"] == 0 and s[split]["wrong_runs"] == 0
    assert s["usable"] is False and s["unusable_reasons"]


def test_a_split_without_right_cases_is_not_usable(tmp_path):
    cases = [c for c in CASES if c["case_id"] != "r2"]
    s = scoring.write(tmp_path, cases, scoring.run_judges(cases, {"a": answer_key}, runs=1), runs=1, expected_judges=("a",))
    assert s["usable"] is False and any("test" in r and "right" in r for r in s["unusable_reasons"])


# --- the record: what scores.json states, and verify ---------------------------------------------------------------------------

def test_scores_record_the_judges_runs_counts_and_the_raw_hash(tmp_path):
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"b": answer_key, "a": always_agree}, runs=3), runs=3, expected_judges=JUDGES)
    on_disk = json.loads((tmp_path / "scores.json").read_text(encoding="utf-8"))
    assert on_disk == s
    assert s["judges"] == ["a", "b"] and s["n_judges"] == 2 and s["runs"] == 3
    assert s["cases"] == {"train": {"right": 1, "wrong": 2}, "test": {"right": 1, "wrong": 2}}
    assert s["raw_sha256"] == hashlib.sha256((tmp_path / "raw.jsonl").read_bytes()).hexdigest()
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []


def test_verify_reports_an_answer_edited_after_write(tmp_path):
    scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": answer_key, "b": answer_key}, runs=2), runs=2, expected_judges=JUDGES)
    path = tmp_path / "raw.jsonl"
    lines = path.read_text(encoding="utf-8").splitlines()
    for i, line in enumerate(lines):
        row = json.loads(line)
        if row["case_id"] == "w1" and row["judge"] == "a" and row["run"] == 1:
            row["answer"] = "agree"
            lines[i] = json.dumps(row)
        if row["case_id"] == "w1" and row["judge"] == "b" and row["run"] == 1:
            row["answer"] = "agree"
            lines[i] = json.dumps(row)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    problems = scoring.verify(tmp_path, CASES, expected_judges=JUDGES)
    assert any("sha256" in p for p in problems)
    assert any("wrong_accepted" in p for p in problems)


def test_verify_reports_a_hash_change_alone(tmp_path):
    scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": answer_key, "b": answer_key}, runs=1), runs=1, expected_judges=JUDGES)
    path = tmp_path / "raw.jsonl"
    path.write_bytes(path.read_bytes().replace(b'"cited_text": "x"', b'"cited_text": "y"', 1))
    problems = scoring.verify(tmp_path, CASES, expected_judges=JUDGES)
    assert len(problems) == 1 and "sha256" in problems[0]


def test_verify_reports_an_edited_error_file(tmp_path):
    scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": times_out, "b": answer_key}, runs=1), runs=1, expected_judges=JUDGES)
    path = tmp_path / "errors.jsonl"
    path.write_text("\n".join(path.read_text(encoding="utf-8").splitlines()[1:]) + "\n", encoding="utf-8")
    assert any("errors.jsonl" in p for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))


def test_score_and_recompute_share_no_function():
    import ast
    tree = ast.parse(Path(scoring.__file__).read_text(encoding="utf-8"))
    funcs = {n.name: n for n in tree.body if isinstance(n, ast.FunctionDef)}

    def called(name, seen):
        if name in seen or name not in funcs:
            return seen
        seen.add(name)
        for node in ast.walk(funcs[name]):
            if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
                called(node.func.id, seen)
        return seen
    assert called("score", set()) & called("recompute", set()) == set()
    assert "score" in called("score", set()) and "recompute" in called("recompute", set())


# --- the event log -----------------------------------------------------------------------------------------------------------

def test_without_a_batch_dir_no_event_is_written(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    scoring.run_judges(CASES, {"a": times_out, "b": answer_key}, runs=1)
    assert list(tmp_path.iterdir()) == []


def test_with_a_batch_dir_each_judge_call_writes_one_event(tmp_path):
    batch = tmp_path / "batch"
    raw = scoring.run_judges(CASES, {"a": times_out, "b": answer_key}, runs=2, batch_dir=batch, batch_id="b1",
                             served_model={"b": "model-b"})
    rows, bad = events.read_events_report(batch)
    assert bad == [] and len(rows) == len(raw) == len(CASES) * 2 * 2
    assert {r["segment"] for r in rows} == {"judge"} and {r["batch_id"] for r in rows} == {"b1"}
    by_key = {(r["finding_id"], r["name"], r["attempt"]): r for r in rows}
    for r in raw:
        ev = by_key[(r["case_id"], r["judge"], r["run"])]
        if r["error_class"] is not None:
            assert ev["outcome"] == "error" and ev["error_class"] == r["error_class"] == "timeout"
        else:
            assert ev["outcome"] == r["answer"] and ev["error_class"] is None
            assert ev["gen_ai.response.model"] == "model-b"


def test_a_batch_dir_needs_a_batch_id(tmp_path):
    with pytest.raises(ValueError):
        scoring.run_judges(CASES, {"a": answer_key}, runs=1, batch_dir=tmp_path)


def test_an_unknown_served_model_judge_is_refused():
    with pytest.raises(ValueError):
        scoring.run_judges(CASES, {"a": answer_key}, runs=1, served_model={"z": "m"})


# --- fix round 1: verify recounts every reported number -------------------------------------------------------------------------

def _record(tmp_path, judges=None, runs=2):
    judges = judges or {"a": answer_key, "b": always_agree}
    scoring.write(tmp_path, CASES, scoring.run_judges(CASES, judges, runs=runs), runs=runs, expected_judges=JUDGES)
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []
    return tmp_path / "scores.json"


def _edit_scores(path, mutate):
    data = json.loads(path.read_text(encoding="utf-8"))
    mutate(data)
    path.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8")


def test_verify_reports_wrong_runs_inflated_in_scores_json(tmp_path):
    path = _record(tmp_path)
    _edit_scores(path, lambda d: d["train"].update(wrong_runs=d["train"]["wrong_runs"] + 10))
    problems = scoring.verify(tmp_path, CASES, expected_judges=JUDGES)
    assert any("train wrong_runs" in p for p in problems)


def test_verify_reports_an_acceptance_moved_between_origins(tmp_path):
    path = _record(tmp_path, {"a": always_agree, "b": always_agree})

    def move(d):
        d["test"]["by_origin"]["real_past_mistake"]["wrong_accepted"] -= 2
        d["test"]["by_origin"]["planted"]["wrong_accepted"] += 2
    _edit_scores(path, move)
    problems = scoring.verify(tmp_path, CASES, expected_judges=JUDGES)
    assert any("test real_past_mistake wrong_accepted" in p for p in problems)
    assert any("test planted wrong_accepted" in p for p in problems)
    assert not any(p.startswith("test wrong_accepted") for p in problems)   # the split total is unchanged


def test_verify_reports_a_changed_unscored_count(tmp_path):
    path = _record(tmp_path)
    _edit_scores(path, lambda d: d["test"]["by_origin"]["planted"].update(wrong_unscored=3))
    assert any("test planted wrong_unscored" in p for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))
    _edit_scores(path, lambda d: d["test"]["by_origin"]["planted"].update(wrong_unscored=0, unscored=4))
    assert any("test planted unscored" in p for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))


@pytest.mark.parametrize("metric", list(scoring.METRICS) + ["wrong_accepted_upper"])
def test_verify_names_every_metric_edited_in_a_split_and_in_an_origin(tmp_path, metric):
    path = _record(tmp_path)
    _edit_scores(path, lambda d: d["train"].update({metric: d["train"][metric] + 1}))
    assert any(p.startswith("train %s:" % metric) for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))
    _record_clean = json.loads(path.read_text(encoding="utf-8"))
    _record_clean["train"][metric] -= 1
    _record_clean["test"]["by_origin"]["planted"][metric] += 1
    path.write_text(json.dumps(_record_clean), encoding="utf-8")
    assert any(p.startswith("test planted %s:" % metric) for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))


def test_verify_reports_a_changed_recorded_runs(tmp_path):
    path = _record(tmp_path)
    _edit_scores(path, lambda d: d.update(runs=3))
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES)   # recompute refuses: no row for run 3
    _edit_scores(path, lambda d: d.update(runs=2))
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []
    assert any("intended runs" in p for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES, runs=3))


# --- final review wave (Task 12 N1): verify recounts the top level too -------------------------------------------------------------

def _unusable_record(tmp_path):
    """A record with usable false: every case of the train split errors for judge a, so train has no scored run."""
    def dodges_train(case):
        if case["case_id"] in ("r1", "w1", "w2"):
            raise TimeoutError("long material")
        return answer_key(case)
    scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": dodges_train, "b": answer_key}, runs=2), runs=2, expected_judges=JUDGES)
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []
    return tmp_path / "scores.json"


def test_recompute_counts_the_top_level_as_score_does(tmp_path):
    rows = [r for r in scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=2)
            if not (r["case_id"] == "w1" and r["judge"] == "b" and r["run"] == 2)]
    s = scoring.write(tmp_path, CASES, rows, runs=2, expected_judges=JUDGES)
    again = scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=2, expected_judges=JUDGES)
    for key in scoring.TOP_LEVEL + ("runs",):
        assert again[key] == s[key], key
    assert again["incomplete"] == [{"case_id": "w1", "run": 2, "missing_judges": ["b"]}]
    path = _unusable_record(tmp_path / "u")
    s = json.loads(path.read_text(encoding="utf-8"))
    again = scoring.recompute(tmp_path / "u" / "raw.jsonl", CASES, runs=2, expected_judges=JUDGES)
    assert s["usable"] is False and again["usable"] is False
    assert again["unusable_reasons"] == s["unusable_reasons"] == ["train: no scored right run", "train: no scored wrong run"]


def test_verify_reports_usable_flipped_from_false_to_true(tmp_path):
    path = _unusable_record(tmp_path)
    _edit_scores(path, lambda d: d.update(usable=True, unusable_reasons=[]))
    problems = scoring.verify(tmp_path, CASES, expected_judges=JUDGES)
    assert any(p.startswith("usable:") for p in problems) and any(p.startswith("unusable_reasons:") for p in problems)


def test_verify_reports_usable_written_as_one_not_true(tmp_path):
    path = _record(tmp_path)
    _edit_scores(path, lambda d: d.update(usable=1))
    assert any(p.startswith("usable:") for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))


@pytest.mark.parametrize("key, mutate", [
    ("cases", lambda d: d["cases"]["test"].update(wrong=9)),
    ("judges", lambda d: d.update(judges=["a"])),
    ("n_judges", lambda d: d.update(n_judges=3)),
])
def test_verify_reports_an_edited_top_level_entry(tmp_path, key, mutate):
    path = _record(tmp_path)
    _edit_scores(path, mutate)
    problems = scoring.verify(tmp_path, CASES, expected_judges=JUDGES)
    assert [p for p in problems if p.startswith(key + ":")], problems


def test_verify_reports_incomplete_emptied(tmp_path):
    rows = [r for r in scoring.run_judges(CASES, {"a": always_agree, "b": always_agree}, runs=2)
            if not (r["case_id"] == "w1" and r["judge"] == "b" and r["run"] == 2)]
    scoring.write(tmp_path, CASES, rows, runs=2, expected_judges=JUDGES)
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []
    _edit_scores(tmp_path / "scores.json", lambda d: d.update(incomplete=[]))
    assert any(p.startswith("incomplete:") for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))


def test_verify_reports_a_missing_top_level_entry(tmp_path):
    path = _record(tmp_path)
    _edit_scores(path, lambda d: d.pop("usable"))
    assert any(p.startswith("usable:") and "<missing>" in p for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))


@pytest.mark.parametrize("text", ["[1, 2]\n", "\"scores\"\n", "null\n", "not json\n"])
def test_verify_reports_a_scores_file_that_is_not_an_object(tmp_path, text):
    _record(tmp_path)
    (tmp_path / "scores.json").write_text(text, encoding="utf-8")
    problems = scoring.verify(tmp_path, CASES, expected_judges=JUDGES)
    assert len(problems) == 1 and "scores.json is not" in problems[0]


# --- the pessimistic bound ---------------------------------------------------------------------------------------------------

def test_the_upper_bound_exceeds_wrong_accepted_by_exactly_the_unscored_wrong_runs(tmp_path):
    def dodges(case):
        if case["case_id"] in ("w1", "w3", "w4"):
            raise TimeoutError("long material")
        return reply("agree")
    s = scoring.write(tmp_path, CASES, scoring.run_judges(CASES, {"a": dodges, "b": always_agree}, runs=2), runs=2, expected_judges=JUDGES)
    for split in SPLITS_:
        assert s[split]["wrong_accepted_upper"] == s[split]["wrong_accepted"] + s[split]["wrong_unscored"]
    assert s["train"]["wrong_accepted"] == 2 and s["train"]["wrong_unscored"] == 2 and s["train"]["wrong_accepted_upper"] == 4
    assert s["test"]["wrong_accepted"] == 0 and s["test"]["wrong_unscored"] == 4 and s["test"]["wrong_accepted_upper"] == 4
    assert s["test"]["by_origin"]["real_past_mistake"]["wrong_accepted_upper"] == 2
    assert s["test"]["by_origin"]["owner_confirmed"]["wrong_accepted_upper"] == 0
    again = scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=2, expected_judges=JUDGES)
    assert again["test"]["wrong_accepted_upper"] == 4 and again["train"]["wrong_accepted_upper"] == 4
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []
    _edit_scores(tmp_path / "scores.json", lambda d: d["test"].update(wrong_accepted_upper=0))
    assert any("test wrong_accepted_upper" in p for p in scoring.verify(tmp_path, CASES, expected_judges=JUDGES))


SPLITS_ = ("train", "test")


# --- the intended number of runs ---------------------------------------------------------------------------------------------

def _cannot_score_or_write_or_recompute(tmp_path, rows, runs):
    with pytest.raises(ValueError):
        scoring.score(CASES, rows, runs=runs, expected_judges=JUDGES)
    with pytest.raises(ValueError):
        scoring.write(tmp_path / "w", CASES, rows, runs=runs, expected_judges=JUDGES)
    assert not (tmp_path / "w" / "raw.jsonl").exists()
    _write_raw(tmp_path / "raw.jsonl", rows)
    with pytest.raises(ValueError):
        scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=runs, expected_judges=JUDGES)


def test_a_wholly_missing_middle_run_is_refused(tmp_path):
    rows = scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=3)
    _cannot_score_or_write_or_recompute(tmp_path, [r for r in rows if r["run"] != 2], 3)


def test_a_wholly_missing_last_run_is_refused(tmp_path):
    rows = scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=3)
    _cannot_score_or_write_or_recompute(tmp_path, [r for r in rows if r["run"] != 3], 3)


def test_a_run_above_the_intended_runs_is_refused(tmp_path):
    rows = scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=3)
    _cannot_score_or_write_or_recompute(tmp_path, rows, 2)


def test_a_partly_missing_run_stays_incomplete_not_refused(tmp_path):
    rows = scoring.run_judges(CASES, {"a": answer_key, "b": always_agree}, runs=3)
    rows = [r for r in rows if not (r["run"] == 2 and r["judge"] == "b" and r["case_id"] != "r1")]
    s = scoring.write(tmp_path, CASES, rows, runs=3, expected_judges=JUDGES)
    assert s["runs"] == 3 and len(s["incomplete"]) == 5
    assert scoring.verify(tmp_path, CASES, expected_judges=JUDGES) == []


@pytest.mark.parametrize("bad", [0, -1, True, 2.0, "2", None])
def test_a_bad_intended_runs_is_refused(tmp_path, bad):
    rows = _raw()
    with pytest.raises(ValueError):
        scoring.score(CASES, rows, runs=bad, expected_judges=JUDGES)
    with pytest.raises(ValueError):
        scoring.write(tmp_path / "w", CASES, rows, runs=bad, expected_judges=JUDGES)
    _write_raw(tmp_path / "raw.jsonl", rows)
    with pytest.raises(ValueError):
        scoring.recompute(tmp_path / "raw.jsonl", CASES, runs=bad, expected_judges=JUDGES)


def test_the_intended_runs_are_required_and_recorded(tmp_path):
    with pytest.raises(TypeError):
        scoring.score(CASES, _raw(), expected_judges=JUDGES)
    s = scoring.write(tmp_path, CASES, _raw(), runs=2, expected_judges=JUDGES)
    assert s["runs"] == 2 and json.loads((tmp_path / "scores.json").read_text(encoding="utf-8"))["runs"] == 2
