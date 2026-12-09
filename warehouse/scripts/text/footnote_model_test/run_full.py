"""Text slice F task FM: the full footnote model test. Questions approved by the owner on 2026-12-09 (baseline
baseline_text_footnote_model_pilot_2026-12-09.md): Q1 once per status (yes, no, cannot_tell), Q2 once per footnote (what the
footnote applies to). Sonnet and Jev only (Haiku dropped by the owner), one question per call, options forward and reversed.

Usage (warehouse venv; ASCII output only):
  python run_full.py claude <items.csv> <out_dir> <env_file> [--limit N]
  python run_full.py jev <items.csv> <out_dir> <env_file> [--limit N]
  python run_full.py jevcheck <items.csv> <out_dir> <env_file> [--limit N]    Jev as a check on Sonnet's forward answers
  python run_full.py score <items.csv> <out_dir>                              answers.csv and adjudicate.csv, no call

items.csv is docs/fm_full_items.csv (item_id, text; nothing else is sent). Resumable; hard caps on calls counted in
<out_dir>/<arm>_calls.jsonl over all runs: Claude 2,500, Jev 3,650. Three consecutive errors stop an arm. Uses the call and
run functions of run_pilot.py. No answer key exists: nothing score prints is an accuracy.
"""
import csv
import json
import random
import re
import sys
from pathlib import Path

import requests

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_pilot as rp  # noqa: E402

rp.CAPS = {"claude": 2500, "jev": 3650}
SONNET = "claude-sonnet-5-5"
Q1 = ("Does the footnote assert that the investments it applies to {phrase}? Answer yes only if the footnote asserts it of those "
      "investments. Answer no if it only says that some unnamed investments may, if it describes a policy, a calculation or a "
      "movement table, or if it is about the fund's own borrowings.")
PHRASES = {
    "nonaccrual": "are on non-accrual status",
    "non_qualifying": "are not qualifying assets under Section 55(a) of the Investment Company Act of 1940",
    "restricted": "are, or may be deemed, restricted securities",
    "pik": "pay or may pay some or all of their interest or dividends in kind (PIK) under their terms",
    "unfunded": "have an unfunded or undrawn commitment",
}
YN = {"yes": "The footnote asserts this.", "no": "The footnote does not assert this.",
      "cannot_tell": "The text does not allow choosing yes or no with confidence."}
Q2 = "What does the footnote apply to?"
SCOPE = {
    "marked_investments": "The specific investments that carry its marker.",
    "whole_schedule": "Every investment in the schedule, or every investment of a named class, with or without named exceptions.",
    "table_or_list": "It introduces a table or list printed with the footnote; the detail per investment is in that table.",
    "explanation": "It explains a column, an abbreviation, a convention or how a number is calculated, and says nothing about "
                   "the status of particular investments.",
    "fund_level": "It is about the fund itself (its borrowings, expenses, policies, totals), not about investments.",
    "cannot_tell": "The text does not allow choosing one option with confidence.",
}
QUESTIONS = {st: (Q1.format(phrase=p), YN) for st, p in PHRASES.items()}
QUESTIONS["scope"] = (Q2, SCOPE)
CHECK_Q = ("A reviewer read the footnote and answered the question below with '{answer}' ({meaning}) Is the reviewer's answer "
           "correct?\nQuestion: {question}")


def ordered(options, order):
    keys = list(options) if order == "fwd" else list(reversed(list(options)))
    return {k: options[k] for k in keys}


def claude_call(key, question, options, text):
    opts = "\n".join("- %s: %s" % (k, v) for k, v in options.items())
    system = (rp.INTRO + question + "\n\nAllowed answers (choose exactly one key):\n" + opts
              + '\n\nReply with one JSON object and nothing else: {"answer": "<key>", "confidence": <0 to 1>}')
    body = {"model": SONNET, "max_tokens": 1000, "system": system, "output_config": {"effort": "low"},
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
    if ans not in options:
        ans = "unparsed"
    u = d.get("usage", {})
    return {"answer": ans, "confidence": conf, "in": u.get("input_tokens", 0), "out": u.get("output_tokens", 0)}, None, d


def main():
    mode, items_path, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    limit = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else None
    items = rp.read_items(items_path, limit)
    out.mkdir(parents=True, exist_ok=True)
    rids = [("%s__%s" % (iid, q), iid, q, text) for iid, text in items for q in QUESTIONS]
    if mode == "claude":
        key = rp.read_key(sys.argv[4], "ANTHROPIC_API_KEY")
        for order in ("fwd", "rev"):
            jobs = [(rid, (key, QUESTIONS[q][0], ordered(QUESTIONS[q][1], order), text)) for rid, _, q, text in rids]
            rp.run("claude_sonnet_%s" % order, out, jobs, claude_call, 6)
    elif mode == "jev":
        key = rp.read_key(sys.argv[4], "TYPESAFE_API_KEY")
        for order in ("fwd", "rev"):
            jobs = [(rid, (key, {"schema_version": "footnote-status.v2", "footnote_text": text}, rp.INTRO + QUESTIONS[q][0],
                           ordered(QUESTIONS[q][1], order))) for rid, _, q, text in rids]
            rp.run("jev_%s" % order, out, jobs, rp.jev_call, 3)
    elif mode == "jevcheck":
        key = rp.read_key(sys.argv[4], "TYPESAFE_API_KEY")
        sonnet = rp.load(out, "claude_sonnet_fwd")
        jobs = []
        for rid, _, q, text in rids:
            ans = sonnet.get(rid, {}).get("answer")
            if ans in QUESTIONS[q][1] and ans != "cannot_tell":
                jobs.append((rid, (key, {"schema_version": "footnote-status-check.v2", "footnote_text": text,
                                         "reviewer_answer": ans},
                                   rp.INTRO + CHECK_Q.format(answer=ans, meaning=QUESTIONS[q][1][ans], question=QUESTIONS[q][0]),
                                   rp.CHECK_OPTIONS)))
        rp.run("jevcheck", out, jobs, rp.jev_call, 3)
    elif mode == "score":
        arms = ["claude_sonnet_fwd", "claude_sonnet_rev", "jev_fwd", "jev_rev"]
        data = {a: rp.load(out, a) for a in arms}
        check = rp.load(out, "jevcheck")
        text = dict(items)
        rows = []
        for rid, iid, q, _ in rids:
            ans = [data[a].get(rid, {}).get("answer", "") for a in arms]
            jp = [data[a].get(rid, {}).get("probabilities", {}) for a in ("jev_fwd", "jev_rev")]
            jtop = ["%.2f" % max(p.values()) if p else "" for p in jp]
            c = check.get(rid, {})
            rows.append({"request_id": rid, "item_id": iid, "question": q, **dict(zip(arms, ans)), "jev_fwd_top_p": jtop[0],
                         "jev_rev_top_p": jtop[1], "jevcheck": c.get("answer", ""), "distinct_answers": len({a for a in ans if a})})
        with open(out / "answers.csv", "w", encoding="utf-8", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(rows[0]), lineterminator="\n")
            w.writeheader()
            w.writerows(rows)
        for a in arms:
            d = data[a]
            print("%s: %d answers, unparsed %d, input tokens %d output %d, mean secs %.1f" % (
                a, len(d), sum(v["answer"] == "unparsed" for v in d.values()), sum(v.get("in", 0) for v in d.values()),
                sum(v.get("out", 0) for v in d.values()), sum(v.get("secs", 0) for v in d.values()) / max(len(d), 1)))
        print("questions %d; all four runs one answer %d" % (len(rows), sum(r["distinct_answers"] == 1 for r in rows)))
        for a, b in [("claude_sonnet_fwd", "claude_sonnet_rev"), ("jev_fwd", "jev_rev"), ("claude_sonnet_fwd", "jev_fwd")]:
            print("  %s vs %s: differ on %d" % (a, b, sum(r[a] != r[b] for r in rows)))
        for q in QUESTIONS:
            sub = [r for r in rows if r["question"] == q]
            counts = {}
            for r in sub:
                counts[r["claude_sonnet_fwd"]] = counts.get(r["claude_sonnet_fwd"], 0) + 1
            print("  %-15s not unanimous %3d; Sonnet forward answers %s" % (q, sum(r["distinct_answers"] != 1 for r in sub),
                                                                           dict(sorted(counts.items()))))
        print("Jev check on Sonnet forward:", {k: sum(r["jevcheck"] == k for r in rows) for k in ("correct", "incorrect",
                                                                                                    "cannot_tell", "")})
        flagged = [r for r in rows if r["distinct_answers"] != 1 or r["jevcheck"] in ("incorrect", "cannot_tell")]
        rest = [r for r in rows if r not in flagged]
        positive = [r for r in rest if r["question"] != "scope" and r["claude_sonnet_fwd"] == "yes"]
        other = [r for r in rest if r not in positive]
        random.Random(20261209).shuffle(other)
        with open(out / "adjudicate.csv", "w", encoding="utf-8", newline="") as f:
            w = csv.writer(f, lineterminator="\n")
            w.writerow(["why", "request_id", "question"] + arms + ["jev_fwd_top_p", "jev_rev_top_p", "jevcheck", "owner_answer",
                                                                    "text"])
            for why, group in (("disagreement", flagged), ("unanimous_yes", positive), ("unanimous_sample", other[:30])):
                for r in group:
                    w.writerow([why, r["request_id"], r["question"]] + [r[a] for a in arms]
                               + [r["jev_fwd_top_p"], r["jev_rev_top_p"], r["jevcheck"], "", text[r["item_id"]]])
        print("to adjudicate: disagreements %d, unanimous yes %d, unanimous sample %d -> %s" % (
            len(flagged), len(positive), min(len(other), 30), out / "adjudicate.csv"))
    else:
        sys.exit("unknown mode")


if __name__ == "__main__":
    main()
