r"""Text slice F task F2c: draft the status of each footnote wording family with Sonnet, for the owner's sheet.

Usage (warehouse venv, from the warehouse folder; ASCII output only):
  python scripts\text\footnote_model_test\run_rules.py claude <items.csv> <out_dir> <env_file> [--limit N]
  python scripts\text\footnote_model_test\run_rules.py sheet <items.csv> <out_dir> <sheet.csv>      no call

items.csv is docs/f2_family_items.csv (one row per fund and wording family; only the text is sent). One question per call:
one per status of seeds/footnote_status.csv (the question the owner approved on 2026-12-09 and the model test measured, with
the seed's phrase), and one new question, who the footnote is about (the company, one investment, or neither); each asked
twice, options forward and reversed. Sonnet (claude-sonnet-5-5, effort low), the owner's decision of 2026-12-10. Resumable;
hard cap on calls counted in <out_dir>/claude_calls.jsonl over all runs: 4,000. Three consecutive errors stop a run.
Nothing here is a ruling: the sheet is read by the owner. The 'about' question was not part of the model test.
The sheet's owner_ruling column is filled from <sheet folder>/f2_family_rulings.csv (item_id, owner_ruling, basis) where that
file exists, so writing the sheet again never loses a ruling. A status that exists by owner ruling only (no question was
asked for it in the run on disk) shows empty answers.
"""
import csv
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import run_full as rf  # noqa: E402
import run_pilot as rp  # noqa: E402

rp.CAPS = {"claude": 4000, "jev": 0}
SEED = HERE.parent.parent.parent / "seeds" / "footnote_status.csv"
ABOUT_Q = "Who or what is the footnote about?"
ABOUT = {
    "issuer": "The portfolio company as a whole: what it says holds for every investment the fund has in that company (for "
              "example the fund's ownership or control of the company, or the company's status under a law).",
    "position": "One particular investment or kind of investment (a loan, a tranche, a security, a commitment): it need not "
                "hold for the fund's other investments in the same company.",
    "general": "No particular company or investment: it explains a column, a rate, a convention or a total, or is about the "
               "fund itself.",
    "cannot_tell": "The text does not allow choosing one option with confidence.",
}


def questions():
    with open(SEED, encoding="utf-8", newline="") as f:
        q = {r["status_code"]: (rf.Q1.format(phrase=r["question_phrase"]), rf.YN) for r in csv.DictReader(f)}
    q["about"] = (ABOUT_Q, ABOUT)
    return q


def main():
    mode, items_path, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    limit = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else None
    items = rp.read_items(items_path, limit)
    qs = questions()
    arms = ["claude_sonnet_fwd", "claude_sonnet_rev"]
    if mode == "claude":
        out.mkdir(parents=True, exist_ok=True)
        key = rp.read_key(sys.argv[4], "ANTHROPIC_API_KEY")
        for arm in arms:
            order = arm.rsplit("_", 1)[1]
            jobs = [("%s__%s" % (iid, q), (key, qs[q][0], rf.ordered(qs[q][1], order), text)) for iid, text in items for q in qs]
            rp.run(arm, out, jobs, rf.claude_call, 6)
    elif mode == "sheet":
        data = {a: rp.load(out, a) for a in arms}
        with open(items_path, encoding="utf-8", newline="") as f:
            meta = list(csv.DictReader(f))
        cols = ["item_id", "cik", "family_key", "filings", "first_report_date", "last_report_date", "scopes",
                "tagged_in_some_filing", "marker_links", "tag_links", "name_cell_links", "marker_column_links"]
        missing = 0
        rulings_path = Path(sys.argv[4]).parent / "f2_family_rulings.csv"
        rulings = {}
        if rulings_path.exists():
            with open(rulings_path, encoding="utf-8", newline="") as f:
                rulings = {r["item_id"]: r["owner_ruling"] for r in csv.DictReader(f)}
        asked = {q for q in qs if any(rid.endswith("__" + q) for rid in data[arms[0]])}
        with open(sys.argv[4], "w", encoding="utf-8", newline="") as f:
            w = csv.writer(f, lineterminator="\n")
            w.writerow(cols + [x for q in qs for x in (q + "_proposed", q + "_fwd", q + "_rev")] + ["to_read", "owner_ruling", "text"])
            for m in meta:
                row, read = [m[c] for c in cols], []
                for q in qs:
                    a, b = (data[arm].get("%s__%s" % (m["item_id"], q), {}).get("answer", "") for arm in arms)
                    if q not in asked:
                        row += ["", "", ""]
                        continue
                    missing += (a == "") + (b == "")
                    row += [a if a == b else "differs", a, b]
                    if a != b or (q != "about" and a != "no") or (q == "about" and a == "cannot_tell"):
                        read.append(q)
                w.writerow(row + ["; ".join(read), rulings.get(m["item_id"], ""), m["text"]])
        for a in arms:
            d = data[a]
            print("%s: %d answers, unparsed %d, input tokens %d output %d" % (
                a, len(d), sum(v["answer"] == "unparsed" for v in d.values()), sum(v.get("in", 0) for v in d.values()),
                sum(v.get("out", 0) for v in d.values())))
        print("items %d, questions each %d, answers missing %d -> %s" % (len(meta), len(qs), missing, sys.argv[4]))
    else:
        sys.exit("unknown mode")


if __name__ == "__main__":
    main()
