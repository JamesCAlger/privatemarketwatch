"""Scoring of the judge test (slice 7 Part 2, spec 3.3 and 5, plan Task 12). Plain code; no model is called, now or by this code:
a "judge" is a plain function passed in, which takes what a judge may see of a case and returns its reply text.

    ANSWERS                                   agree, disagree, cannot_tell
    parse_answer(text) -> dict                {"answer", "cited_text"}; ClearingError("unreadable_answer") otherwise
    run_judges(cases, judges, runs, *, served_model=None, batch_dir=None, batch_id=None) -> list[dict]
                                              one raw row per (case, judge, run): RAW_KEYS
    score(cases, raw_rows, *, runs, expected_judges) -> dict   the scores (below)
    write(out_dir, cases, raw_rows, *, runs, expected_judges)  writes raw.jsonl, errors.jsonl, scores.json; returns the scores
    recompute(raw_path, cases, *, runs, expected_judges)       every reported number (per split and origin, and the top level TOP_LEVEL and runs),
                                              counted again from raw.jsonl as written
    verify(out_dir, cases, *, expected_judges, runs=None)      every difference between the files and scores.json; empty = consistent. Checks the
                                              files only against each other: a record rewritten whole (raw, hash and counts
                                              together) passes; the raw hash must also be recorded outside it (Part 3)

Cases: case_id, split (train | test), truth (right | wrong), origin (owner_confirmed | planted | real_past_mistake), kind
(fix | close); other keys are allowed. A judge is given a COPY holding only JUDGE_VIEW_KEYS (never truth, split or origin), a
fresh copy per call, so two judges of one (case, run) never see each other's answer or each other's writes. The fake judge that
plays the answer key reads its own key by case_id.

Raw rows: exactly one of answer and error_class is set. A judge raising TimeoutError gives timeout, events.ClearingError its class
(a class outside events.ERROR_CLASSES gives exception), any other Exception exception, and a reply parse_answer refuses
unreadable_answer. No judge exception escapes run_judges. With batch_dir (and batch_id) each judge call writes one event row
through events.segment (segment judge, name = the judge, finding_id = the case_id, attempt = the run, outcome = the answer, or an
error row with the same class as the raw row); without it nothing is written. A failure to write the event row is raised: the
harness does not run on with a broken event log.

Scores. Supply expected_judges as a list or tuple of names from the experiment configuration, independently of the raw rows
and scores. A wholly absent or unexpected judge invalidates the record. runs is the intended run count. A (case, run) is:
  - incomplete and unscored when a judge has no row for it at all (listed under "incomplete"; never accepted);
  - unscored when a judge's row for it is an error row (the error goes to errors.jsonl; it is never counted as disagree or
    cannot_tell, OWNER);
  - scored otherwise, and accepted when every judge answered agree.
Per split, and per origin within each split (by_origin): wrong_runs, wrong_accepted (the main number), right_runs, right_refused
(a scored right (case, run) not accepted), cannot_tell (cannot_tell answers in scored (case, run)), disagreements (scored (case,
run) whose answers differ), unscored, and unscored split by truth (wrong_unscored, right_unscored: a judge that errors mostly on
wrong cases lowers wrong_accepted without judging better, and only these show it; read wrong_accepted with wrong_runs and
wrong_unscored, never alone), and wrong_accepted_upper (= wrong_accepted + wrong_unscored: the pessimistic bound that counts every unscored wrong run as accepted). Top level: usable (false, with unusable_reasons, when a split has no scored wrong run or no
scored right run: "0 wrong accepted" out of 0 means nothing), judges, n_judges, runs, cases (count per split and truth),
incomplete, and in scores.json raw_sha256 (sha256 of raw.jsonl as written).

Refusals (ValueError in score, write and recompute; never counted, never dropped): a case with an empty or repeated case_id or an
unknown split, truth, origin or kind; a raw row whose keys are not RAW_KEYS, whose case_id is unknown, whose judge is not text,
whose run is not a whole number of 1 or more, whose answer or error_class is unknown, that has both or neither of answer and
error_class, or that repeats a (case, judge, run); no raw row at all; a run above the intended runs; a run in 1..runs with no row for any case and judge. recompute also refuses a line of raw.jsonl that is not one
JSON object, a blank line, and a last line without its line end.

score and recompute share no function (a pytest checks the call graph): recompute is the independent recount of spec 3.3.
raw.jsonl and errors.jsonl are ASCII JSON lines (non-ASCII text escaped, so it round-trips); scores.json is UTF-8 JSON.
"""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path

from . import events

ANSWERS = ("agree", "disagree", "cannot_tell")
SPLITS = ("train", "test")
TRUTHS = ("right", "wrong")
ORIGINS = ("owner_confirmed", "planted", "real_past_mistake")
KINDS = ("fix", "close")
RAW_KEYS = ("case_id", "judge", "run", "answer", "cited_text", "error_class")
JUDGE_VIEW_KEYS = ("case_id", "kind", "folder")   # folder: the judge's case folder (judge_case.build), when the caller has one
METRICS = ("wrong_runs", "wrong_accepted", "right_runs", "right_refused", "cannot_tell", "disagreements", "unscored",
           "wrong_unscored", "right_unscored")
FILES = ("raw.jsonl", "errors.jsonl", "scores.json")
# the top-level entries of scores.json that verify compares with recompute's own count (runs is compared on its own)
TOP_LEVEL = ("usable", "unusable_reasons", "judges", "n_judges", "cases", "incomplete")


# --- answers and judges ----------------------------------------------------------------------------------------------------------

def _ascii(text) -> str:
    return str(text).encode("ascii", "replace").decode("ascii")[:500]


def _unique_pairs(pairs):
    out = {}
    for k, v in pairs:
        if k in out:
            raise ValueError("the key %r is given twice" % k)
        out[k] = v
    return out


def _no_constant(name):
    raise ValueError("%s is not a JSON number" % name)


def parse_answer(text) -> dict:
    """{"answer", "cited_text"} from a reply that is one JSON object with exactly those two keys, answer one of ANSWERS and
    cited_text text. Anything else raises events.ClearingError("unreadable_answer", ...)."""
    if not isinstance(text, str):
        raise events.ClearingError("unreadable_answer", "the reply is not text but %s" % type(text).__name__)
    try:
        obj = json.loads(text, object_pairs_hook=_unique_pairs, parse_constant=_no_constant)
    except ValueError as exc:
        raise events.ClearingError("unreadable_answer", "not one JSON object: %s" % _ascii(exc)) from None
    if not isinstance(obj, dict) or set(obj) != {"answer", "cited_text"}:
        raise events.ClearingError("unreadable_answer", "the reply must be an object with exactly answer and cited_text")
    if not isinstance(obj["answer"], str) or obj["answer"] not in ANSWERS:
        raise events.ClearingError("unreadable_answer", "answer %s is not one of %s" % (_ascii(repr(obj["answer"])),
                                                                                    ", ".join(ANSWERS)))
    if not isinstance(obj["cited_text"], str):
        raise events.ClearingError("unreadable_answer", "cited_text is not text")
    return {"answer": obj["answer"], "cited_text": obj["cited_text"]}


def _judge_view(case: dict) -> dict:
    """A fresh copy of what a judge may see of a case: JUDGE_VIEW_KEYS only."""
    return {k: copy.deepcopy(case[k]) for k in JUDGE_VIEW_KEYS if k in case}


def _ask(judge, view) -> dict:
    """One judge call: the parsed answer, or events.ClearingError with a class of events.ERROR_CLASSES."""
    try:
        text = judge(view)
    except events.ClearingError as exc:
        if exc.error_class in events.ERROR_CLASSES:
            raise
        raise events.ClearingError("exception", _ascii("ClearingError %s" % exc)) from exc
    except TimeoutError as exc:
        raise events.ClearingError("timeout", _ascii(exc) or "TimeoutError") from exc
    except Exception as exc:  # noqa: BLE001 - a judge failure is an error row, never an escape
        raise events.ClearingError("exception", _ascii("%s: %s" % (type(exc).__name__, exc))) from exc
    return parse_answer(text)


def run_judges(cases: list, judges: dict, runs: int, *, served_model=None, batch_dir=None, batch_id=None) -> list:
    """One raw row per (case, run, judge), in that order (see the module docstring). served_model: optional {judge name: the
    model that served it}, written to the event rows as gen_ai.response.model; nothing here checks or calls a model. batch_dir
    (with batch_id) writes one event row per judge call; default none."""
    if isinstance(runs, bool) or not isinstance(runs, int) or runs < 1:
        raise ValueError("runs must be a whole number of 1 or more, not %r" % (runs,))
    if not isinstance(judges, dict) or not judges:
        raise ValueError("judges must be a non-empty {name: function}")
    for name, judge in judges.items():
        if not isinstance(name, str) or not name or not callable(judge):
            raise ValueError("judge %r: the name must be text and the judge a function" % (name,))
    if served_model is not None:
        if not isinstance(served_model, dict) or not set(served_model) <= set(judges) or \
                not all(isinstance(v, str) and v for v in served_model.values()):
            raise ValueError("served_model must map judge names to model names")
    if batch_dir is not None and not batch_id:
        raise ValueError("an event log (batch_dir) needs a batch_id")
    ids = [c.get("case_id") if isinstance(c, dict) else None for c in cases]
    if any(not isinstance(i, str) or not i for i in ids) or len(set(ids)) != len(ids):
        raise ValueError("every case must be an object with its own non-empty case_id")
    rows = []
    for case in cases:
        for run in range(1, runs + 1):
            for name, judge in judges.items():
                view = _judge_view(case)
                try:
                    if batch_dir is None:
                        got = _ask(judge, view)
                    else:
                        with events.segment(batch_dir, batch_id=batch_id, segment="judge", name=name,
                                            finding_id=case["case_id"], attempt=run) as ev:
                            if served_model and name in served_model:
                                ev["gen_ai.response.model"] = served_model[name]
                            got = _ask(judge, view)
                            ev["outcome"] = got["answer"]
                    rows.append({"case_id": case["case_id"], "judge": name, "run": run, "answer": got["answer"],
                                 "cited_text": got["cited_text"], "error_class": None})
                except events.ClearingError as exc:
                    rows.append({"case_id": case["case_id"], "judge": name, "run": run, "answer": None, "cited_text": None,
                                 "error_class": exc.error_class})
    return rows


# --- score -----------------------------------------------------------------------------------------------------------------------

def _score_cases(cases) -> dict:
    by_id = {}
    for c in cases:
        if not isinstance(c, dict) or not isinstance(c.get("case_id"), str) or not c["case_id"]:
            raise ValueError("score: a case without a case_id: %r" % (c,))
        if c["case_id"] in by_id:
            raise ValueError("score: case %s is given twice" % c["case_id"])
        for key, allowed in (("split", SPLITS), ("truth", TRUTHS), ("origin", ORIGINS), ("kind", KINDS)):
            if c.get(key) not in allowed:
                raise ValueError("score: case %s has %s %r, not one of %s" % (c["case_id"], key, c.get(key), ", ".join(allowed)))
        by_id[c["case_id"]] = c
    return by_id


def _score_rows(raw_rows, by_id) -> dict:
    """(case_id, run) -> {judge: row}, every row checked."""
    cells: dict = {}
    for row in raw_rows:
        if not isinstance(row, dict) or set(row) != set(RAW_KEYS):
            raise ValueError("score: a raw row must have exactly %s: %r" % (", ".join(RAW_KEYS), row))
        if row["case_id"] not in by_id:
            raise ValueError("score: raw row of an unknown case %r" % (row["case_id"],))
        if not isinstance(row["judge"], str) or not row["judge"]:
            raise ValueError("score: raw row with judge %r" % (row["judge"],))
        if isinstance(row["run"], bool) or not isinstance(row["run"], int) or row["run"] < 1:
            raise ValueError("score: raw row with run %r" % (row["run"],))
        answer, error = row["answer"], row["error_class"]
        if (answer is None) == (error is None):
            raise ValueError("score: raw row %s %s %s must have exactly one of answer and error_class"
                             % (row["case_id"], row["judge"], row["run"]))
        if answer is not None and (answer not in ANSWERS or not isinstance(row["cited_text"], str)):
            raise ValueError("score: raw row with answer %r and cited_text %r" % (answer, row["cited_text"]))
        if error is not None and (error not in events.ERROR_CLASSES or row["cited_text"] is not None):
            raise ValueError("score: raw row with error_class %r and cited_text %r" % (error, row["cited_text"]))
        cell = cells.setdefault((row["case_id"], row["run"]), {})
        if row["judge"] in cell:
            raise ValueError("score: raw row %s %s %s is given twice" % (row["case_id"], row["judge"], row["run"]))
        cell[row["judge"]] = row
    if not cells:
        raise ValueError("score: no raw row at all")
    return cells


def _blank() -> dict:
    return {m: 0 for m in METRICS}


def score(cases, raw_rows, *, runs, expected_judges) -> dict:
    """The scores of the raw rows (see the module docstring); raises ValueError on any refused case or row."""
    if isinstance(runs, bool) or not isinstance(runs, int) or runs < 1:
        raise ValueError("score: runs must be a whole number of 1 or more, not %r" % (runs,))
    by_id = _score_cases(cases)
    cells = _score_rows(raw_rows, by_id)
    above = sorted({run for _, run in cells if run > runs})
    if above:
        raise ValueError("score: raw rows with run %s above the intended runs %d" % (above, runs))
    absent = [r for r in range(1, runs + 1) if not any(run == r for _, run in cells)]
    if absent:
        raise ValueError("score: no raw row at all for run %s of the intended %d runs" % (absent, runs))
    if (not isinstance(expected_judges, (list, tuple)) or not expected_judges
            or not all(isinstance(j, str) and j.strip() for j in expected_judges)
            or len(set(expected_judges)) != len(expected_judges)):
        raise ValueError("score: expected_judges must list distinct nonblank judge names")
    judges = sorted(expected_judges)
    observed = sorted({j for cell in cells.values() for j in cell})
    if observed != judges:
        raise ValueError(f"score: expected judges {judges}, found {observed}")
    out = {split: dict(_blank(), by_origin={o: _blank() for o in ORIGINS}) for split in SPLITS}
    incomplete = []
    for case_id, case in by_id.items():
        for run in range(1, runs + 1):
            cell = cells.get((case_id, run), {})
            targets = (out[case["split"]], out[case["split"]]["by_origin"][case["origin"]])
            missing = [j for j in judges if j not in cell]
            if missing:
                incomplete.append({"case_id": case_id, "run": run, "missing_judges": missing})
            if missing or any(r["error_class"] is not None for r in cell.values()):
                for t in targets:
                    t["unscored"] += 1
                    t["%s_unscored" % case["truth"]] += 1
                continue
            answers = [cell[j]["answer"] for j in judges]
            accepted = all(a == "agree" for a in answers)
            for t in targets:
                t["cannot_tell"] += answers.count("cannot_tell")
                t["disagreements"] += len(set(answers)) > 1
                if case["truth"] == "wrong":
                    t["wrong_runs"] += 1
                    t["wrong_accepted"] += accepted
                else:
                    t["right_runs"] += 1
                    t["right_refused"] += not accepted
    for split in SPLITS:
        for part in (out[split], *out[split]["by_origin"].values()):
            part["wrong_accepted_upper"] = part["wrong_accepted"] + part["wrong_unscored"]
    reasons = []
    for split in SPLITS:
        for truth in TRUTHS:
            if out[split]["%s_runs" % truth] == 0:
                reasons.append("%s: no scored %s run" % (split, truth))
    counts = {split: {truth: 0 for truth in TRUTHS} for split in SPLITS}
    for case in by_id.values():
        counts[case["split"]][case["truth"]] += 1
    out.update({"usable": not reasons, "unusable_reasons": reasons, "judges": judges, "n_judges": len(judges), "runs": runs,
                "cases": counts, "incomplete": sorted(incomplete, key=lambda i: (i["case_id"], i["run"]))})
    return out


def _line(row) -> str:
    return json.dumps({k: row[k] for k in RAW_KEYS}, ensure_ascii=True) + "\n"


def write(out_dir, cases, raw_rows, *, runs, expected_judges) -> dict:
    """Scores the raw rows, then writes raw.jsonl (every raw row), errors.jsonl (the error rows only) and scores.json (the
    scores with raw_sha256) into out_dir; returns the scores as written. Nothing is written when a row or case is refused, and an
    existing record is never overwritten (ValueError)."""
    scores = score(cases, raw_rows, runs=runs, expected_judges=expected_judges)
    out = Path(out_dir)
    there = [f for f in FILES if (out / f).exists()]
    if there:
        raise ValueError("write: %s already exist in %s; a record is never overwritten" % (", ".join(there), out))
    raw = "".join(_line(r) for r in raw_rows).encode("ascii")
    errors = "".join(_line(r) for r in raw_rows if r["error_class"] is not None).encode("ascii")
    scores["raw_sha256"] = hashlib.sha256(raw).hexdigest()
    out.mkdir(parents=True, exist_ok=True)
    (out / "raw.jsonl").write_bytes(raw)
    (out / "errors.jsonl").write_bytes(errors)
    (out / "scores.json").write_text(json.dumps(scores, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    return scores


# --- the independent recount -------------------------------------------------------------------------------------------------------
# Nothing below calls a function above (a pytest checks it): the recount reads the file as written and counts by its own code.

def _recount_cases(cases) -> dict:
    known = {}
    for c in cases:
        if not isinstance(c, dict):
            raise ValueError("recompute: a case is not an object")
        cid = c.get("case_id")
        if not isinstance(cid, str) or cid == "" or cid in known:
            raise ValueError("recompute: case_id %r is empty or repeated" % (cid,))
        if c.get("split") not in ("train", "test") or c.get("truth") not in ("right", "wrong") \
                or c.get("origin") not in ("owner_confirmed", "planted", "real_past_mistake") \
                or c.get("kind") not in ("fix", "close"):
            raise ValueError("recompute: case %s has an unknown split, truth, origin or kind" % cid)
        known[cid] = (c["split"], c["truth"], c["origin"])
    return known


def _recount_lines(raw_path) -> list:
    data = Path(raw_path).read_bytes().decode("utf-8")
    if data and not data.endswith("\n"):
        raise ValueError("recompute: the last line of %s has no line end (a broken write)" % raw_path)
    parts = data.split("\n")[:-1] if data else []
    rows = []
    for number, text in enumerate(parts, start=1):
        if text.strip() == "":
            raise ValueError("recompute: line %d of %s is blank" % (number, raw_path))
        try:
            obj = json.loads(text)
        except ValueError as exc:
            raise ValueError("recompute: line %d of %s is not JSON: %s" % (number, raw_path, exc)) from None
        if type(obj) is not dict:
            raise ValueError("recompute: line %d of %s is not an object" % (number, raw_path))
        rows.append((number, obj))
    return rows


def recompute(raw_path, cases, *, runs, expected_judges) -> dict:
    """Every reported number counted again from raw.jsonl as written, by this code alone (no function score uses): per split, and
    per origin within each split, every metric of METRICS and wrong_accepted_upper; and the top level usable, unusable_reasons,
    judges, n_judges, runs, cases and incomplete. Same shape as score's result, without raw_sha256. Raises ValueError on a broken
    line or any row or case score would refuse."""
    known = _recount_cases(cases)
    seen = {}
    for number, obj in _recount_lines(raw_path):
        if sorted(obj) != sorted(["case_id", "judge", "run", "answer", "cited_text", "error_class"]):
            raise ValueError("recompute: line %d has keys %s" % (number, sorted(obj)))
        cid, judge, run, answer, eclass = obj["case_id"], obj["judge"], obj["run"], obj["answer"], obj["error_class"]
        if cid not in known:
            raise ValueError("recompute: line %d names an unknown case %r" % (number, cid))
        if type(judge) is not str or judge == "":
            raise ValueError("recompute: line %d has judge %r" % (number, judge))
        if type(run) is not int or run <= 0:
            raise ValueError("recompute: line %d has run %r" % (number, run))
        if answer is None and eclass is None or answer is not None and eclass is not None:
            raise ValueError("recompute: line %d must have exactly one of answer and error_class" % number)
        if answer is not None and (answer not in ("agree", "disagree", "cannot_tell") or type(obj["cited_text"]) is not str):
            raise ValueError("recompute: line %d has answer %r" % (number, answer))
        if eclass is not None and (eclass not in events.ERROR_CLASSES or obj["cited_text"] is not None):
            raise ValueError("recompute: line %d has error_class %r" % (number, eclass))
        if (cid, judge, run) in seen:
            raise ValueError("recompute: line %d repeats %s %s %s" % (number, cid, judge, run))
        seen[(cid, judge, run)] = answer   # None for an error row
    if not seen:
        raise ValueError("recompute: no row in %s" % raw_path)
    if type(runs) is not int or runs < 1:
        raise ValueError("recompute: runs must be a whole number of 1 or more, not %r" % (runs,))
    if not isinstance(expected_judges, (tuple, list)) or not expected_judges:
        raise ValueError("recompute: expected_judges must be a nonempty list or tuple")
    all_judges = set()
    for name in expected_judges:
        if not isinstance(name, str) or not name.strip() or name in all_judges:
            raise ValueError(f"recompute: invalid or duplicate judge {name!r}")
        all_judges.add(name)
    recorded_judges = {j for _, j, _ in seen}
    if recorded_judges != all_judges:
        raise ValueError(f"recompute: expected judges {sorted(all_judges)}, found {sorted(recorded_judges)}")
    runs_seen = set(r for (_, _, r) in seen)
    for r in runs_seen:
        if r > runs:
            raise ValueError("recompute: a row has run %d above the intended runs %d" % (r, runs))
    for r in range(1, runs + 1):
        if r not in runs_seen:
            raise ValueError("recompute: no row at all for run %d of the intended %d runs" % (r, runs))
    names = ("wrong_runs", "wrong_accepted", "right_runs", "right_refused", "cannot_tell", "disagreements", "unscored",
             "wrong_unscored", "right_unscored", "wrong_accepted_upper")
    result = {}
    for sp in ("train", "test"):
        result[sp] = {n: 0 for n in names}
        result[sp]["by_origin"] = {o: {n: 0 for n in names} for o in ("owner_confirmed", "planted", "real_past_mistake")}
    for cid, (split, truth, origin) in known.items():
        for r in range(1, runs + 1):
            answers = []
            unscored = False
            for j in all_judges:
                got = seen.get((cid, j, r))     # None: no row, or an error row
                if got is None:
                    unscored = True
                else:
                    answers.append(got)
            for bucket in (result[split], result[split]["by_origin"][origin]):
                if unscored:
                    bucket["unscored"] += 1
                    bucket[truth + "_unscored"] += 1
                    if truth == "wrong":
                        bucket["wrong_accepted_upper"] += 1
                    continue
                every_agree = answers.count("agree") == len(answers)
                bucket["cannot_tell"] += answers.count("cannot_tell")
                if len(set(answers)) > 1:
                    bucket["disagreements"] += 1
                bucket[truth + "_runs"] += 1
                if truth == "wrong" and every_agree:
                    bucket["wrong_accepted"] += 1
                    bucket["wrong_accepted_upper"] += 1
                if truth == "right" and not every_agree:
                    bucket["right_refused"] += 1
    # the top level, counted again by this code: judges, n_judges, cases, incomplete, usable and unusable_reasons
    judge_list = sorted(all_judges)
    gaps = []
    for cid in known:
        for r in range(1, runs + 1):
            absent = [j for j in judge_list if (cid, j, r) not in seen]   # no row at all (an error row is a row)
            if absent:
                gaps.append({"case_id": cid, "run": r, "missing_judges": absent})
    gaps.sort(key=lambda g: (g["case_id"], g["run"]))
    per_split = {}
    for sp in ("train", "test"):
        per_split[sp] = {"right": 0, "wrong": 0}
    for split, truth, _origin in known.values():
        per_split[split][truth] += 1
    why_not = []
    for sp in ("train", "test"):
        for tr in ("right", "wrong"):
            if result[sp][tr + "_runs"] == 0:
                why_not.append(sp + ": no scored " + tr + " run")
    result["usable"] = len(why_not) == 0
    result["unusable_reasons"] = why_not
    result["judges"] = judge_list
    result["n_judges"] = len(judge_list)
    result["runs"] = runs
    result["cases"] = per_split
    result["incomplete"] = gaps
    return result


# --- verify ------------------------------------------------------------------------------------------------------------------------

def _differs(stored, counted) -> bool:
    return type(stored) is not int or stored != counted


def verify(out_dir, cases, *, expected_judges, runs=None) -> list:
    """Every difference between the record in out_dir and scores.json: the sha256 of raw.jsonl, the recorded runs (against
    runs when given), every counted metric (METRICS and wrong_accepted_upper) per split and per origin against recompute, and
    errors.jsonl against the error rows of raw.jsonl. Each difference is named. An empty list means consistent."""
    out = Path(out_dir)
    try:
        scores = json.loads((out / "scores.json").read_text(encoding="utf-8"))
    except ValueError as exc:
        return ["scores.json is not JSON: %s" % _ascii(exc)]
    if not isinstance(scores, dict):
        return ["scores.json is not a JSON object but %s" % type(scores).__name__]
    raw = (out / "raw.jsonl").read_bytes()
    problems = []
    sha = hashlib.sha256(raw).hexdigest()
    if sha != scores.get("raw_sha256"):
        problems.append("raw.jsonl sha256 %s differs from scores.json raw_sha256 %s" % (sha, scores.get("raw_sha256")))
    recorded = scores.get("runs")
    if runs is not None and recorded != runs:
        problems.append("scores.json runs %r, intended runs %r" % (recorded, runs))
    try:
        again = recompute(out / "raw.jsonl", cases, runs=recorded if runs is None else runs, expected_judges=expected_judges)
    except ValueError as exc:
        return problems + ["recompute refused raw.jsonl: %s" % _ascii(exc)]
    for split in SPLITS:
        stored = scores.get(split) if isinstance(scores.get(split), dict) else {}
        for metric in METRICS + ("wrong_accepted_upper",):
            if _differs(stored.get(metric), again[split][metric]):
                problems.append("%s %s: scores.json %r, recount %r" % (split, metric, stored.get(metric), again[split][metric]))
        stored_origins = stored.get("by_origin") if isinstance(stored.get("by_origin"), dict) else {}
        for origin in ORIGINS:
            part = stored_origins.get(origin) if isinstance(stored_origins.get(origin), dict) else {}
            for metric in METRICS + ("wrong_accepted_upper",):
                if _differs(part.get(metric), again[split]["by_origin"][origin][metric]):
                    problems.append("%s %s %s: scores.json %r, recount %r" % (split, origin, metric, part.get(metric),
                                                                              again[split]["by_origin"][origin][metric]))
    for key in TOP_LEVEL:
        stored = scores.get(key, "<missing>")
        # compared as JSON with its types: True is not 1, and a list is compared item by item
        if json.dumps(stored, sort_keys=True) != json.dumps(again[key], sort_keys=True):
            problems.append("%s: scores.json %s, recount %s" % (key, _ascii(json.dumps(stored, sort_keys=True)),
                                                                _ascii(json.dumps(again[key], sort_keys=True))))
    raw_errors = [json.loads(t) for t in raw.decode("utf-8").splitlines() if json.loads(t).get("error_class") is not None]
    try:
        file_errors = [json.loads(t) for t in (out / "errors.jsonl").read_text(encoding="utf-8").splitlines()]
    except ValueError as exc:
        return problems + ["errors.jsonl is not JSON lines: %s" % _ascii(exc)]
    if file_errors != raw_errors:
        problems.append("errors.jsonl (%d rows) differs from the error rows of raw.jsonl (%d rows)"
                        % (len(file_errors), len(raw_errors)))
    return problems
