r"""Text slice F task F2e: draft the footnote_status rules from the owner sheet (docs/f2_family_sheet.csv).

Usage (from warehouse/):  .venv\Scripts\python.exe scripts\text\f2_draft_footnote_rules.py [--check]

Writes scripts/text/footnote_rules.json: a list of {cik, kind, valid_from, valid_to, parameter}, one rule per sheet row that
can have one. Deterministic; --check writes nothing and exits 1 if the file would change.

A row gets a rule when
  - the owner ruled it: owner_ruling is "statuses=<codes separated by +, or none>; about=<issuer|position|general|undecided>"
    (either part may be left out; a part left out is taken from the draft), draft_source owner_ruled; or
  - Sonnet gave the same answer in both runs to every status question, and none of them is cannot_tell: the statuses are
    the questions answered yes, draft_source sonnet_two_runs_agree. Nobody has read such a rule.
A row with a status question the two runs disagree on, or answered cannot_tell, and no owner ruling gets NO rule: its
footnotes stay unclassified (int_footnote_class, under a ceiling) until the owner rules.
about: the two runs' answer where they agree and it is not cannot_tell, else undecided.
valid_from is the first report date the family was seen at; valid_to is open.
"""
import csv
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
SHEET = os.path.join(WAREHOUSE, "docs", "f2_family_sheet.csv")
SEED = os.path.join(WAREHOUSE, "seeds", "footnote_status.csv")
OUT = os.path.join(HERE, "footnote_rules.json")
ABOUT = ("issuer", "position", "general", "undecided")


def owner(text, codes):
    """(statuses or None, about or None) from an owner_ruling cell. Raises ValueError on anything else."""
    statuses = about = None
    for part in (p.strip() for p in text.split(";") if p.strip()):
        name, _, value = part.partition("=")
        name, value = name.strip(), value.strip()
        if name == "statuses":
            statuses = [] if value == "none" else sorted(set(v.strip() for v in value.split("+")))
            if any(s not in codes for s in statuses):
                raise ValueError("unknown status in owner_ruling %r" % text)
        elif name == "about" and value in ABOUT:
            about = value
        else:
            raise ValueError("owner_ruling not understood: %r" % text)
    return statuses, about


def main():
    with open(SEED, encoding="utf-8", newline="") as f:
        codes = [r["status_code"] for r in csv.DictReader(f)]
    with open(SHEET, encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    rules, skipped = [], 0
    for r in rows:
        # a status with no drafted answer (it exists by owner ruling only) is not a disagreement
        answers = [r[c + "_proposed"] for c in codes if r.get(c + "_proposed", "") != ""]
        ruled_statuses, ruled_about = owner(r["owner_ruling"], codes) if r["owner_ruling"].strip() else (None, None)
        if ruled_statuses is None and any(a not in ("yes", "no") for a in answers):
            skipped += 1
            continue
        drafted = sorted(c for c in codes if r.get(c + "_proposed", "") == "yes")
        about = r["about_proposed"] if r["about_proposed"] in ABOUT[:3] else "undecided"
        is_owner = ruled_statuses is not None or ruled_about is not None
        rules.append({
            "cik": r["cik"], "kind": "footnote_status", "valid_from": r["first_report_date"], "valid_to": "",
            "parameter": {
                "family_key": r["family_key"],
                "example_text": " ".join(r["text"].split())[:200].strip(),
                "statuses": drafted if ruled_statuses is None else ruled_statuses,
                "about": ruled_about or about,
                "draft_source": "owner_ruled" if is_owner else "sonnet_two_runs_agree",
                "note": ("Owner ruling on docs/f2_family_sheet.csv: " + r["owner_ruling"].strip()) if is_owner else "",
            }})
    rules.sort(key=lambda x: (x["cik"], x["parameter"]["family_key"], x["valid_from"]))
    text = json.dumps(rules, indent=2, sort_keys=True, ensure_ascii=True) + "\n"
    old = open(OUT, encoding="utf-8", newline="").read() if os.path.exists(OUT) else ""
    print("rules %d (owner ruled %d), sheet rows with no rule %d" % (
        len(rules), sum(x["parameter"]["draft_source"] == "owner_ruled" for x in rules), skipped))
    if "--check" in sys.argv:
        if text != old:
            print("footnote_rules.json would change")
            sys.exit(1)
        return
    if text != old:
        with open(OUT, "w", encoding="utf-8", newline="") as f:
            f.write(text)


if __name__ == "__main__":
    main()
