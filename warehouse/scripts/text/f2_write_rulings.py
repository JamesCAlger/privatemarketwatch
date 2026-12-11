r"""Text slice F task F2: the owner's rulings of 2026-12-10 on the footnote sheet, written as docs/f2_family_rulings.csv.

Usage (from warehouse/):  .venv\Scripts\python.exe scripts\text\f2_write_rulings.py

The owner read the 87 sheet rows marked to_read in eight groups in a live session and accepted the agent's recommendation for
every group ("accept all"). This script records that: it reads docs/f2_family_sheet.csv, gives each to_read row the ruling of
its group, and refuses to write unless every to_read row gets exactly one ruling. The groups are stated by status draft and,
where a draft does not decide the group, by family key (first six characters). A record of one session, not a rule engine:
later rulings are added to the CSV by hand or by a script of their own.
"""
import csv
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.realpath(os.path.join(HERE, "..", "..", "docs"))
CODES = ("nonaccrual", "non_qualifying", "restricted", "pik", "unfunded")
BASIS = "owner 2026-12-10, live session, accepting the agent's recommendation for the group: "

ISSUER_NON_QUALIFYING = "this portfolio company is not a qualifying asset"
F_ARES_TABLES = {"6080b4", "e84ad7", "e43c2a", "c172d3", "512191", "4a8dab"}   # Ares commitments tables, marked beside the company
F_APOLLO_TABLES = {"72f4c7", "b2bce1"}                                           # Apollo commitments table, marked on rows
F_INVESTEE_FUNDS = {"6073f8", "698b7b"}                                           # BCRED Investee Funds table
H_OPEN = {"8f5fc9", "93133e", "bf33ac", "4d65c3", "a86e0c"}                      # the five families the two runs left open


def ruling(r):
    k = r["family_key"][:6]
    yes = [c for c in CODES if r[c + "_proposed"] == "yes"]
    text = " ".join(r["text"].lower().split())
    if k in H_OPEN:
        return "statuses=none", "H, open families: no status"
    if k in F_ARES_TABLES:
        return "statuses=issuer_commitment; about=issuer", "F, commitments table marked beside the company: an issuer-level status of its own"
    if k in F_APOLLO_TABLES:
        return "statuses=unfunded; about=position", "F, commitments table marked on position rows"
    if k in F_INVESTEE_FUNDS:
        return "statuses=none", "F, Investee Funds table: the footnote does not say the marked position is unfunded"
    if yes == ["nonaccrual"]:
        return "statuses=nonaccrual; about=position", "A, non-accrual (a partial non-accrual counts, owner ruling of the same day)"
    if yes == ["non_qualifying"]:
        about = "issuer" if ISSUER_NON_QUALIFYING in text else "position"
        return "statuses=non_qualifying; about=" + about, "B, not a qualifying asset"
    if yes == ["restricted"] and "whole_schedule" in r["scopes"]:
        return "statuses=restricted; about=general", "G, schedule-wide restricted note; applied to no position until that task is built"
    if yes == ["restricted"]:
        return "statuses=restricted; about=position", "C, restricted, marked on individual positions"
    if yes == ["unfunded"]:
        return "statuses=unfunded; about=position", "D, unfunded, stated of the position"
    if not yes and all(r[c + "_proposed"] == "no" for c in CODES):
        return "statuses=none", "E, no status; only whom the note is about was undecided"
    return None


def main():
    with open(os.path.join(DOCS, "f2_family_sheet.csv"), encoding="utf-8", newline="") as f:
        rows = [r for r in csv.DictReader(f) if r["to_read"].strip()]
    out, groups = [], {}
    for r in rows:
        got = ruling(r)
        if got is None:
            sys.exit("no group for %s" % r["item_id"])
        out.append((r["item_id"], got[0], BASIS + got[1]))
        groups[got[1][0]] = groups.get(got[1][0], 0) + 1
    print("rows ruled %d; by group %s" % (len(out), dict(sorted(groups.items()))))
    with open(os.path.join(DOCS, "f2_family_rulings.csv"), "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["item_id", "owner_ruling", "basis"])
        w.writerows(sorted(out))


if __name__ == "__main__":
    main()
