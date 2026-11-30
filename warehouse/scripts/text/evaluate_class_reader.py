"""Text slice C task C7: the evaluation of the class reader (kind class of propose_rules.py). Standard library only; reads the run folder
(manifest.tsv, proposals/), writes <run folder>/evaluation.txt and <run folder>/class_reader_rows.tsv. Runs on a partial folder (a
pilot): only units with at least one proposal or raw reply file are evaluated; the others are counted as not sent.

Usage: python evaluate_class_reader.py <run_dir>        (or: python evaluate_proposals.py <run_dir> --kind class)

Measures, per field (category, lien, instrument_type, issuer_kind) and per fund (CIK), each split by whether the vocabulary line is on
the unsure list (unsure_other not empty):
  (a) repeat agreement: the replies of the order fwd and of the order rev give the same value (units with two valid replies).
  (b) agreement with the vocabulary where fwd and rev agree. not_stated matches an EMPTY vocabulary value; cannot_tell never matches.
  (c) confident and different: fwd and rev agree, both say high confidence, the value differs from the vocabulary and is not cannot_tell.
      Listed in full, most positions first.
  (d) invalid or missing replies (a reply file that does not pass valid_class_reply is kept as .raw.txt by the sender).
Nothing here accepts or changes a mapping line.
"""
import csv
import json
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from class_proposal_contract import FIELDS, NOT_STATED, CANNOT_TELL, valid_class_reply  # noqa: E402

HEADER = [
    "The vocabulary (scripts/text/class_vocabulary.csv) was written by an agent and re-read here by a second agent. The owner has not",
    "accepted it. So (b) is agreement between two readers, not correctness. Agreement with a model is not correctness; the second reader",
    "may share the first agent's reading habits. No page was read by a person.",
    "Adoption rule (plan, section The LLM run): the reader is NOT adopted on agreement alone. It is adopted as a flag only if repeat-run",
    "agreement and agreement with owner-accepted rows are both high AND its disagreements, read one by one, include real mapping errors.",
    "If it only agrees, it adds nothing and is dropped. It never sets a value.",
]
ROW_COLS = ["unit_key", "cik", "source", "text_printed", "positions", "unsure", "field", "fwd", "rev", "vocabulary", "fwd_confidence",
            "rev_confidence", "fwd_rev_agree", "vocabulary_agree", "class", "fwd_reason", "rev_reason"]


def read_manifest(run):
    with open(run / "manifest.tsv", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))


def read_reply(run, unit, order):
    """(reply dict or None, state) with state ok, invalid (a .raw.txt or a json that fails the check) or missing."""
    j = run / "proposals" / ("%s_%s.json" % (unit, order))
    r = run / "proposals" / ("%s_%s.raw.txt" % (unit, order))
    if j.exists():
        try:
            p = json.loads(j.read_text(encoding="utf-8"))
        except ValueError:
            return None, "invalid"
        return (p, "ok") if valid_class_reply(p) is None else (None, "invalid")
    if r.exists():
        return None, "invalid"
    return None, "missing"


def vocab_matches(reply_value, vocab_value):
    if reply_value == CANNOT_TELL:
        return False
    if reply_value == NOT_STATED:
        return vocab_value == ""
    return reply_value == vocab_value


def evaluate(run):
    run = Path(run)
    manifest = read_manifest(run)
    rows = []
    state_count = defaultdict(int)  # (cik, order, state)
    evaluated, not_sent = [], 0
    for m in manifest:
        replies = {o: read_reply(run, m["unit_key"], o) for o in ("fwd", "rev")}
        if all(s == "missing" for _, s in replies.values()):
            not_sent += 1
            continue
        evaluated.append(m)
        for o, (_, s) in replies.items():
            state_count[(m["cik"], o, s)] += 1
        unsure = "yes" if m["unsure_other"].strip() else "no"
        for fld in FIELDS:
            fw, rv = replies["fwd"][0], replies["rev"][0]
            fv = fw[fld] if fw else ""
            rvv = rv[fld] if rv else ""
            fc = fw["confidence"][fld] if fw else ""
            rc = rv["confidence"][fld] if rv else ""
            both = bool(fw and rv)
            agree = both and fv == rvv
            vocab = m[fld]
            vagree = agree and vocab_matches(fv, vocab)
            if not both:
                cls = "not_two_replies"
            elif not agree:
                cls = "orders_differ"
            elif vagree:
                cls = "agrees_with_vocabulary"
            elif fv == CANNOT_TELL:
                cls = "cannot_tell"
            elif fc == "high" and rc == "high":
                cls = "confident_and_different"
            else:
                cls = "different_not_confident"
            rows.append({"unit_key": m["unit_key"], "cik": m["cik"], "source": m["source"], "text_printed": m["text_printed"],
                         "positions": int(m["positions"] or 0), "unsure": unsure, "field": fld, "fwd": fv, "rev": rvv,
                         "vocabulary": vocab, "fwd_confidence": fc, "rev_confidence": rc, "fwd_rev_agree": "yes" if agree else ("no" if both else ""),
                         "vocabulary_agree": "yes" if vagree else ("no" if agree else ""), "class": cls,
                         "fwd_reason": fw["reason"] if fw else "", "rev_reason": rv["reason"] if rv else ""})
    return manifest, evaluated, not_sent, rows, state_count


def pct(a, b):
    return "%d/%d (%s)" % (a, b, ("%.0f%%" % (100.0 * a / b)) if b else "-")


def measures(rows):
    two = [r for r in rows if r["class"] != "not_two_replies"]
    agree = [r for r in two if r["fwd_rev_agree"] == "yes"]
    return {"two": len(two), "agree": len(agree), "vagree": sum(r["vocabulary_agree"] == "yes" for r in agree),
            "confdiff": sum(r["class"] == "confident_and_different" for r in agree)}


def render(manifest, evaluated, not_sent, rows, state_count):
    out = list(HEADER) + [""]
    out.append("units in the manifest %d; evaluated (at least one reply file) %d; not sent %d" % (len(manifest), len(evaluated), not_sent))
    funds = sorted({m["cik"] for m in manifest})
    out.append("")
    out.append("(d) invalid or missing replies, by fund and order (ok / invalid / missing):")
    for cik in funds:
        parts = ["%s %s" % (o, "/".join(str(state_count.get((cik, o, s), 0)) for s in ("ok", "invalid", "missing"))) for o in ("fwd", "rev")]
        out.append("  %s  %s" % (cik, "  ".join(parts)))
    for split_name, flt in (("all units", None), ("vocabulary line NOT on the unsure list", "no"), ("vocabulary line ON the unsure list", "yes")):
        sub = [r for r in rows if flt is None or r["unsure"] == flt]
        out.append("")
        out.append("== %s ==" % split_name)
        out.append("(a) repeat agreement fwd against rev; (b) agreement with the vocabulary where fwd and rev agree; (c) confident and different")
        out.append("%-26s %-16s %-24s %-24s %s" % ("fund / field", "units", "(a) repeat agreement", "(b) vocabulary agreement", "(c) confident+different"))
        for cik in ["ALL"] + funds:
            for fld in FIELDS:
                rs = [r for r in sub if r["field"] == fld and (cik == "ALL" or r["cik"] == cik)]
                if not rs:
                    continue
                ms = measures(rs)
                out.append("%-26s %-16d %-24s %-24s %d" % ("%s %s" % (cik, fld), len(rs), pct(ms["agree"], ms["two"]),
                                                          pct(ms["vagree"], ms["agree"]), ms["confdiff"]))
    out.append("")
    out.append("(c) confident and different, in full (fwd and rev agree, both high, differ from the vocabulary; most positions first):")
    cd = sorted([r for r in rows if r["class"] == "confident_and_different"], key=lambda r: (-r["positions"], r["cik"], r["text_printed"], r["field"]))
    out.append("positions\tunsure\tcik\tsource\tfield\treader\tvocabulary\ttext")
    for r in cd:
        out.append("%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s" % (r["positions"], r["unsure"], r["cik"], r["source"], r["field"], r["fwd"],
                                                     r["vocabulary"] or "(empty)", r["text_printed"]))
    out.append("rows listed: %d" % len(cd))
    return "\n".join(out) + "\n"


def class_main(run_dir):
    run = Path(run_dir)
    manifest, evaluated, not_sent, rows, state_count = evaluate(run)
    text = render(manifest, evaluated, not_sent, rows, state_count)
    (run / "evaluation.txt").write_text(text, encoding="utf-8", newline="\n")
    with open(run / "class_reader_rows.tsv", "w", encoding="utf-8", newline="\n") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n", quoting=csv.QUOTE_NONE, escapechar="\\")
        w.writerow(ROW_COLS)
        for r in rows:
            w.writerow([str(r[c]).replace("\t", " ").replace("\n", " ") for c in ROW_COLS])
    print(text.encode("ascii", "replace").decode("ascii"))
    return 0


if __name__ == "__main__":
    sys.exit(class_main(sys.argv[1]))
