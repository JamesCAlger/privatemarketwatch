"""Text slice F task FM: read the pilot's answers.csv and print agreement, flips, the Jev check and the items to adjudicate.

Usage: python analyze_pilot.py <items.csv> <out_dir>      No call is made. ASCII output. Writes <out_dir>/adjudicate.csv:
every (item, status) on which the six classifier runs do not all give one answer, or the Jev check says incorrect or
cannot_tell, plus a random 30 of the unanimous ones (seed 20261209), with the footnote text. No answer key exists yet: nothing
here is an accuracy.
"""
import csv
import random
import sys
from pathlib import Path

ARMS = ["claude_sonnet_fwd", "claude_sonnet_rev", "claude_haiku_fwd", "claude_haiku_rev", "jev_fwd", "jev_rev"]
items_path, out = sys.argv[1], Path(sys.argv[2])
with open(items_path, encoding="utf-8", newline="") as f:
    text = {r["item_id"]: r["text"] for r in csv.DictReader(f)}
with open(out / "answers.csv", encoding="utf-8", newline="") as f:
    rows = list(csv.DictReader(f))

print("questions", len(rows), "items", len({r["item_id"] for r in rows}))
print("all six runs give one answer:", sum(r["distinct_answers"] == "1" for r in rows))
for a, b in [("claude_sonnet_fwd", "claude_sonnet_rev"), ("claude_haiku_fwd", "claude_haiku_rev"), ("jev_fwd", "jev_rev"),
             ("claude_sonnet_fwd", "claude_haiku_fwd"), ("claude_sonnet_fwd", "jev_fwd"), ("claude_haiku_fwd", "jev_fwd")]:
    print("  %s vs %s: differ on %d" % (a, b, sum(r[a] != r[b] for r in rows)))
for st in sorted({r["status"] for r in rows}):
    sub = [r for r in rows if r["status"] == st]
    print("status %-15s yes by run: %s; not unanimous %d" % (
        st, " ".join("%d" % sum(r[a] == "yes" for r in sub) for a in ARMS), sum(r["distinct_answers"] != "1" for r in sub)))
print("Jev check on Sonnet forward:", {k: sum(r["jevcheck"] == k for r in rows) for k in ("correct", "incorrect", "cannot_tell", "")})
band = lambda p: "0-0.1" if p <= 0.1 else "0.9-1" if p >= 0.9 else "between"
ps = [float(r[c]) for r in rows for c in ("jev_fwd_p_yes", "jev_rev_p_yes") if r[c] != ""]
print("Jev p(yes) bands:", {b: sum(band(p) == b for p in ps) for b in ("0-0.1", "between", "0.9-1")})

if len(sys.argv) > 3:
    # scores against a key: the owner's ruling where one exists (docs/fm_pilot_rulings.csv), else the unanimous answer.
    # A unanimous answer is only assumed right; the owner read 61 of them on 2026-12-09 and changed none.
    with open(sys.argv[3], encoding="utf-8", newline="") as f:
        ruled = {r["request_id"]: r["owner_answer"] for r in csv.DictReader(f)}
    missing = [r["request_id"] for r in rows if r["distinct_answers"] != "1" and r["request_id"] not in ruled]
    print("key: %d rulings, %d not unanimous and not ruled" % (len(ruled), len(missing)))
    for a in ARMS:
        right = wrong = abstain = 0
        for r in rows:
            k = ruled.get(r["request_id"], r["claude_sonnet_fwd"] if r["distinct_answers"] == "1" else None)
            if k is None:
                continue
            if r[a] == k:
                right += 1
            elif r[a] in ("cannot_tell", "unparsed", ""):
                abstain += 1
            else:
                wrong += 1
        print("  %-18s right %d wrong %d abstained %d" % (a, right, wrong, abstain))

flagged = [r for r in rows if r["distinct_answers"] != "1" or r["jevcheck"] in ("incorrect", "cannot_tell")]
unanimous = [r for r in rows if r not in flagged]
random.Random(20261209).shuffle(unanimous)
sample = unanimous[:30]
with open(out / "adjudicate.csv", "w", encoding="utf-8", newline="") as f:
    w = csv.writer(f, lineterminator="\n")
    w.writerow(["why", "request_id", "status"] + ARMS + ["jev_fwd_p_yes", "jev_rev_p_yes", "jevcheck", "owner_answer", "text"])
    for why, group in (("disagreement", flagged), ("unanimous_sample", sample)):
        for r in group:
            w.writerow([why, r["request_id"], r["status"]] + [r[a] for a in ARMS]
                       + [r["jev_fwd_p_yes"], r["jev_rev_p_yes"], r["jevcheck"], "", text[r["item_id"]]])
print("to adjudicate: disagreements %d, unanimous sample %d -> %s" % (len(flagged), len(sample), out / "adjudicate.csv"))
for r in flagged:
    t = text[r["item_id"]].encode("ascii", "replace").decode()
    print("\n%s | S %s/%s H %s/%s J %s/%s p %s/%s check %s\n   %s" % (
        r["request_id"], r["claude_sonnet_fwd"], r["claude_sonnet_rev"], r["claude_haiku_fwd"], r["claude_haiku_rev"],
        r["jev_fwd"], r["jev_rev"], r["jev_fwd_p_yes"], r["jev_rev_p_yes"], r["jevcheck"], t[:420]))
