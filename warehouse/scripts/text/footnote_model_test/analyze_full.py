"""Text slice F task FM: read the full test's answers.csv. Usage: python analyze_full.py <items.csv> <out_dir> [texts]
Prints, with no call: flips per question kind, the scope confusion between runs, the status questions that are not unanimous,
and the Jev check flags by question. With 'texts', the scope disagreements with their footnote text. ASCII only. No answer
key exists: nothing here is an accuracy.
"""
import collections
import csv
import sys
from pathlib import Path

items_path, out = sys.argv[1], Path(sys.argv[2])
with open(items_path, encoding="utf-8", newline="") as f:
    text = {r["item_id"]: r["text"].encode("ascii", "replace").decode().replace("\n", " ") for r in csv.DictReader(f)}
with open(out / "answers.csv", encoding="utf-8", newline="") as f:
    rows = list(csv.DictReader(f))
S1, S2, J1, J2 = "claude_sonnet_fwd", "claude_sonnet_rev", "jev_fwd", "jev_rev"
for kind, sub in (("status", [r for r in rows if r["question"] != "scope"]), ("scope", [r for r in rows if r["question"] == "scope"])):
    print("%s: %d questions; Sonnet flips %d; Jev flips %d; Sonnet fwd vs Jev fwd differ %d; all four agree %d; Jev check incorrect %d" % (
        kind, len(sub), sum(r[S1] != r[S2] for r in sub), sum(r[J1] != r[J2] for r in sub), sum(r[S1] != r[J1] for r in sub),
        sum(r["distinct_answers"] == "1" for r in sub), sum(r["jevcheck"] == "incorrect" for r in sub)))
scope = [r for r in rows if r["question"] == "scope"]
for a, b in ((S1, J1), (S1, S2), (J1, J2)):
    pairs = collections.Counter((r[a], r[b]) for r in scope if r[a] != r[b])
    print("scope, %s -> %s, where they differ:" % (a, b))
    for (x, y), n in pairs.most_common(12):
        print("   %3d  %s -> %s" % (n, x, y))
stable = [r for r in scope if r[S1] == r[S2] and r[J1] == r[J2]]
print("scope: both models stable %d, of which the two models agree %d" % (len(stable), sum(r[S1] == r[J1] for r in stable)))
print("Jev top p on scope, where Jev fwd == Sonnet fwd / differs:",
      collections.Counter(("agree" if r[S1] == r[J1] else "differ", "p>=0.9" if float(r["jev_fwd_top_p"] or 0) >= 0.9 else "p<0.9")
                          for r in scope))
print("\nstatus questions not unanimous or flagged by the Jev check:")
for r in rows:
    if r["question"] != "scope" and (r["distinct_answers"] != "1" or r["jevcheck"] == "incorrect"):
        print("  %s | S %s/%s J %s/%s p %s/%s check %s\n     %s" % (r["request_id"], r[S1], r[S2], r[J1], r[J2], r["jev_fwd_top_p"],
                                                                    r["jev_rev_top_p"], r["jevcheck"], text[r["item_id"]][:300]))
rulings = [a for a in sys.argv[3:] if a.endswith(".csv")]
if rulings:
    # Status questions only (scope has no key). Key: the owner's ruling where one exists, else the answer all four runs gave.
    # A unanimous answer is only assumed right: the owner read the 31 unanimous yes and a random 30, and overturned one yes.
    with open(rulings[0], encoding="utf-8", newline="") as f:
        ruled = {r["request_id"]: r["owner_answer"] for r in csv.DictReader(f)}
    status = [r for r in rows if r["question"] != "scope"]
    print("\nkey: %d rulings; status questions not unanimous and not ruled: %d" % (
        len(ruled), sum(r["distinct_answers"] != "1" and r["request_id"] not in ruled for r in status)))
    key = {r["request_id"]: ruled.get(r["request_id"], r[S1] if r["distinct_answers"] == "1" else None) for r in status}
    print("key answers:", dict(collections.Counter(v for v in key.values())))
    for a in (S1, S2, J1, J2):
        c = collections.Counter("right" if r[a] == key[r["request_id"]] else "abstained" if r[a] in ("cannot_tell", "unparsed", "")
                                else "wrong" for r in status if key[r["request_id"]] is not None)
        yes = [r for r in status if key[r["request_id"]] == "yes"]
        said = [r for r in status if r[a] == "yes" and key[r["request_id"]] is not None]
        print("  %-18s right %d wrong %d abstained %d; of %d key yes found %d; of %d yes answers %d are key yes" % (
            a, c["right"], c["wrong"], c["abstained"], len(yes), sum(r[a] == "yes" for r in yes), len(said),
            sum(key[r["request_id"]] == "yes" for r in said)))
        for r in status:
            if key[r["request_id"]] is not None and r[a] != key[r["request_id"]]:
                print("       %s answered %s, key %s" % (r["request_id"], r[a], key[r["request_id"]]))
    chk = collections.Counter((r["jevcheck"], "sonnet_right" if r[S1] == key[r["request_id"]] else "sonnet_not_right")
                              for r in status if key[r["request_id"]] is not None)
    print("Jev check on Sonnet forward, status questions:", dict(chk))
    # replay: Sonnet twice; to the owner where the two runs differ, Jev fwd differs, or the check is not 'correct'
    sent = [r for r in status if r[S1] != r[S2] or r[J1] != r[S1] or r["jevcheck"] != "correct"]
    left = [r for r in status if r not in sent and key[r["request_id"]] is not None]
    print("replay: sent to the owner %d of %d; of the rest, Sonnet forward wrong %d" % (
        len(sent), len(status), sum(r[S1] != key[r["request_id"]] for r in left)))
    sent2 = [r for r in status if r[S1] != r[S2]]
    left2 = [r for r in status if r not in sent2 and key[r["request_id"]] is not None]
    print("replay without Jev: sent %d; of the rest, Sonnet forward wrong %d" % (
        len(sent2), sum(r[S1] != key[r["request_id"]] for r in left2)))
if "texts" in sys.argv:
    print("\nscope disagreements:")
    for r in scope:
        if r["distinct_answers"] != "1":
            print("  %s | S %s/%s J %s/%s p %s/%s\n     %s" % (r["item_id"], r[S1], r[S2], r[J1], r[J2], r["jev_fwd_top_p"],
                                                               r["jev_rev_top_p"], text[r["item_id"]][:260]))
