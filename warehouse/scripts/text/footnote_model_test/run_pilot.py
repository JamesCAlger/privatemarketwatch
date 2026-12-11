"""Text slice F task FM: the footnote-status model test. One yes/no question per footnote text and status.

Usage (warehouse venv; ASCII output only):
  python run_pilot.py claude <items.csv> <out_dir> <env_file> [--limit N]     Sonnet and Haiku, options forward and reversed
  python run_pilot.py jev <items.csv> <out_dir> <env_file> [--limit N]        Jev as the classifier, forward and reversed
  python run_pilot.py jevcheck <items.csv> <out_dir> <env_file> [--limit N]   Jev as a check on Sonnet's forward answers
  python run_pilot.py score <items.csv> <out_dir>                             tables, no call

items.csv is docs/fm_pilot_items.csv (item_id, text; the kw_* and sample_group columns are never sent). out_dir is a scratch
folder outside the repository's tracked files. Every call is one request for one (item, status, option order). Resumable: a
request with a saved response is skipped. Hard caps on calls, counted in <out_dir>/<arm>_calls.jsonl over all runs:
Claude 1,100, Jev 750 (owner's go, 2026-12-09). Three consecutive errors stop an arm. Keys are read from the env file and sent
only in the request header. The Anthropic API is called over HTTP (no SDK in the warehouse venv); effort low, as the
2026-11-26 test.
"""
import concurrent.futures as cf
import csv
import json
import re
import sys
import threading
import time
from pathlib import Path

import requests

CLAUDE = {"haiku": "claude-haiku-5-5", "sonnet": "claude-sonnet-5-5"}
JEV_MODEL = "jev-1.13.0"
JEV_ENDPOINT = "https://api.typesafe.ai/v1/systemone"
CAPS = {"claude": 1100, "jev": 750}
ORDERS = {"fwd": ("yes", "no", "cannot_tell"), "rev": ("cannot_tell", "no", "yes")}
OPTION_TEXT = {"yes": "The footnote says this.", "no": "The footnote does not say this.",
               "cannot_tell": "The text does not allow choosing yes or no with confidence."}
INTRO = ("The text is one footnote from a filing of a US business development company (a schedule of investments or another "
         "table of the filing). A footnote is printed once and applies to every investment marked with its number. ")
STATUSES = {
    "nonaccrual": "Does the footnote say that the investment it marks is on non-accrual status? A general description of the "
                  "fund's non-accrual policy, or a count or total of non-accrual loans, is not that.",
    "non_qualifying": "Does the footnote say that the investment it marks is not a qualifying asset under Section 55(a) of the "
                      "Investment Company Act of 1940?",
    "restricted": "Does the footnote say that the investment it marks is, or may be deemed, a restricted security (for example "
                  "acquired in a transaction exempt from registration under the Securities Act)?",
    "pik": "Does the footnote say that the investment it marks pays, or may pay, some or all of its interest or dividends in "
           "kind (PIK)? A description of how PIK interest is accounted for in a table is not that.",
    "unfunded": "Does the footnote say that the investment it marks has an unfunded or undrawn commitment (for example a "
                "revolver or delayed draw term loan that is not fully drawn)?",
}
CHECK_Q = ("A reviewer read the footnote and answered the question below with '{answer}'. Is the reviewer's answer correct?\n"
           "Question: {question}")
CHECK_OPTIONS = {"correct": "The reviewer's answer is correct.", "incorrect": "The reviewer's answer is wrong.",
                 "cannot_tell": "The text does not allow deciding."}
lock = threading.Lock()


def read_items(path, limit):
    with open(path, encoding="utf-8", newline="") as f:
        items = [(r["item_id"], r["text"]) for r in csv.DictReader(f)]
    return items[:limit] if limit else items


def read_key(env_file, name):
    for line in Path(env_file).read_text(encoding="utf-8").splitlines():
        if line.startswith(name + "="):
            return line.split("=", 1)[1].strip().strip('"').strip("'")
    sys.exit("no %s in env file" % name)


def calls_so_far(out, arm):
    p = out / (arm + "_calls.jsonl")
    return sum(1 for _ in open(p, encoding="utf-8")) if p.exists() else 0


def log_call(out, arm, row):
    with lock:
        with open(out / (arm + "_calls.jsonl"), "a", encoding="utf-8") as f:
            f.write(json.dumps(row) + "\n")


def claude_call(key, model_id, question, order, text):
    opts = "\n".join("- %s: %s" % (k, OPTION_TEXT[k]) for k in ORDERS[order])
    system = (INTRO + question + "\n\nAllowed answers (choose exactly one key):\n" + opts
              + '\n\nReply with one JSON object and nothing else: {"answer": "<key>", "confidence": <0 to 1>}')
    body = {"model": model_id, "max_tokens": 1000, "system": system, "output_config": {"effort": "low"},
            "messages": [{"role": "user", "content": json.dumps({"footnote_text": text}, ensure_ascii=False)}]}
    r = requests.post("https://api.anthropic.com/v1/messages", json=body, timeout=(10, 120),
                      headers={"x-api-key": key, "anthropic-version": "2023-06-01", "content-type": "application/json"})
    if r.status_code != 200:
        return None, "http %s %s" % (r.status_code, r.text[:300].encode("ascii", "replace").decode()), {}
    d = r.json()
    out_text = "".join(b.get("text", "") for b in d.get("content", []) if b.get("type") == "text")
    m = re.search(r"\{.*\}", out_text, re.S)
    try:
        o = json.loads(m.group(0))
        ans, conf = str(o.get("answer")), float(o.get("confidence", 0))
    except (AttributeError, ValueError, TypeError):
        ans, conf = "unparsed", 0.0
    if ans not in OPTION_TEXT:
        ans = "unparsed"
    u = d.get("usage", {})
    return {"answer": ans, "confidence": conf, "in": u.get("input_tokens", 0), "out": u.get("output_tokens", 0)}, None, d


def jev_call(key, state, instructions, criteria):
    body = {"model": JEV_MODEL, "state": state,
            "questions": {"label": {"type": "choice", "instructions": instructions, "criteria": criteria}}}
    r = requests.post(JEV_ENDPOINT, json=body, headers={"Authorization": "Bearer " + key}, timeout=(5, 60),
                      allow_redirects=False)
    if r.status_code != 200:
        return None, "http %s %s" % (r.status_code, r.text[:300].encode("ascii", "replace").decode()), {}
    d = r.json()
    a = d.get("answers", {}).get("label", {})
    if d.get("model") != JEV_MODEL or a.get("choice") not in criteria or set(a.get("probabilities", {})) != set(criteria):
        return None, "malformed response", d
    u = d.get("usage", {})
    return {"answer": a["choice"], "confidence": a.get("confidence"), "probabilities": a["probabilities"],
            "in": u.get("input_tokens", 0), "out": u.get("output_tokens", 0)}, None, d


def run(arm, out, jobs, worker, workers):
    """jobs: [(request_id, args)]. Saves <out>/<arm>/<request_id>.json. Stops at the cap or after 3 consecutive errors."""
    (out / arm).mkdir(parents=True, exist_ok=True)
    cap_arm = "claude" if arm.startswith("claude") else "jev"
    todo = [(rid, a) for rid, a in jobs if not (out / arm / (rid + ".json")).exists()]
    room = CAPS[cap_arm] - calls_so_far(out, cap_arm)
    if len(todo) > room:
        print("%s: %d to send but only %d calls left under the cap; sending %d" % (arm, len(todo), room, max(room, 0)))
        todo = todo[:max(room, 0)]
    state = {"errors": 0, "stop": False, "done": 0}
    t0 = time.time()

    def one(job):
        rid, args = job
        if state["stop"]:
            return
        t = time.time()
        try:
            res, err, _raw = worker(*args)
        except requests.RequestException as e:
            res, err = None, type(e).__name__
        log_call(out, cap_arm, {"arm": arm, "request_id": rid, "ok": res is not None, "error": err,
                                "secs": round(time.time() - t, 2)})
        with lock:
            state["done"] += 1
            if res is None:
                state["errors"] += 1
                print("%s %s ERROR %s" % (arm, rid, err), flush=True)
                if state["errors"] >= 3:
                    state["stop"] = True
            else:
                state["errors"] = 0
                (out / arm / (rid + ".json")).write_text(json.dumps(dict(res, request_id=rid, secs=round(time.time() - t, 2))),
                                                         encoding="utf-8")
            if state["done"] % 50 == 0 or state["done"] == len(todo):
                print("%s: %d/%d, %.0fs" % (arm, state["done"], len(todo), time.time() - t0), flush=True)

    with cf.ThreadPoolExecutor(workers) as ex:
        list(ex.map(one, todo))
    print("%s: sent %d, stopped early %s, calls under cap so far %d" % (arm, state["done"], state["stop"],
                                                                         calls_so_far(out, cap_arm)), flush=True)


def load(out, arm):
    return {p.stem: json.loads(p.read_text(encoding="utf-8")) for p in (out / arm).glob("*.json")} if (out / arm).exists() else {}


def main():
    mode, items_path, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    limit = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else None
    items = read_items(items_path, limit)
    out.mkdir(parents=True, exist_ok=True)
    if mode == "claude":
        key = read_key(sys.argv[4], "ANTHROPIC_API_KEY")
        for name, model_id in CLAUDE.items():
            for order in ORDERS:
                jobs = [("%s__%s" % (iid, st), (key, model_id, q, order, text)) for iid, text in items for st, q in STATUSES.items()]
                run("claude_%s_%s" % (name, order), out, jobs, claude_call, 6)
    elif mode == "jev":
        key = read_key(sys.argv[4], "TYPESAFE_API_KEY")
        for order in ORDERS:
            jobs = [("%s__%s" % (iid, st),
                     (key, {"schema_version": "footnote-status.v1", "footnote_text": text}, INTRO + q,
                      {k: OPTION_TEXT[k] for k in ORDERS[order]}))
                    for iid, text in items for st, q in STATUSES.items()]
            run("jev_%s" % order, out, jobs, jev_call, 3)
    elif mode == "jevcheck":
        key = read_key(sys.argv[4], "TYPESAFE_API_KEY")
        sonnet = load(out, "claude_sonnet_fwd")
        jobs = []
        for iid, text in items:
            for st, q in STATUSES.items():
                ans = sonnet.get("%s__%s" % (iid, st), {}).get("answer")
                if ans in ("yes", "no"):
                    jobs.append(("%s__%s" % (iid, st),
                                 (key, {"schema_version": "footnote-status-check.v1", "footnote_text": text,
                                        "reviewer_answer": ans},
                                  INTRO + CHECK_Q.format(answer=ans, question=q), CHECK_OPTIONS)))
        run("jevcheck", out, jobs, jev_call, 3)
    elif mode == "score":
        arms = ["claude_sonnet_fwd", "claude_sonnet_rev", "claude_haiku_fwd", "claude_haiku_rev", "jev_fwd", "jev_rev"]
        data = {a: load(out, a) for a in arms}
        rids = ["%s__%s" % (iid, st) for iid, _ in items for st in STATUSES]
        with open(out / "answers.csv", "w", encoding="utf-8", newline="") as f:
            w = csv.writer(f, lineterminator="\n")
            w.writerow(["request_id", "item_id", "status"] + arms + ["jev_fwd_p_yes", "jev_rev_p_yes", "jevcheck", "jevcheck_conf",
                                                                      "distinct_answers"])
            check = load(out, "jevcheck")
            for rid in rids:
                ans = [data[a].get(rid, {}).get("answer", "") for a in arms]
                p = [data[a].get(rid, {}).get("probabilities", {}).get("yes", "") for a in ("jev_fwd", "jev_rev")]
                c = check.get(rid, {})
                w.writerow([rid] + rid.split("__") + ans + p + [c.get("answer", ""), c.get("confidence", ""),
                                                                 len({a for a in ans if a})])
        for a in arms:
            d = data[a]
            n = len(d)
            print("%s: %d answers, yes %d no %d cannot_tell %d unparsed %d, input tokens %d output %d, mean secs %.1f" % (
                a, n, *(sum(v["answer"] == k for v in d.values()) for k in ("yes", "no", "cannot_tell", "unparsed")),
                sum(v.get("in", 0) for v in d.values()), sum(v.get("out", 0) for v in d.values()),
                sum(v.get("secs", 0) for v in d.values()) / max(n, 1)))
        print("wrote", out / "answers.csv")
    else:
        sys.exit("unknown mode")


if __name__ == "__main__":
    main()
