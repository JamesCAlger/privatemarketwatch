"""Totals slice T9 part 1: one bundle per block that does not tie (the input of the block-remediation agent, kind block of
propose_rules.py). Read-only on the warehouse (target/warehouse.duckdb, read_only=True). Writes nothing to it.

Two sets, into <run folder>/bundles/<set>/<unit_key>.json (UTF-8, sorted keys, compact) and <run folder>/manifest.tsv (OUTSIDE the
bundles folder, never sent):
  real/    every block finding of kind block_not_tied of int_block_finding (the unit key is md5 of the finding id)
  seeded/  every block of every T7 seeded case (int_block_seeded_trial: rows the expectation file lists and the case resolved) whose
           status in the case's scenario is not_tied. The bundle is built from the SEEDED membership and values (the case applied
           to a copy of the membership, as int_block_seeded_trial does), so the agent sees the error. The unit key is md5 of the
           case id and the block's total-row context id. A block that still ties in its scenario (the T7 blind-spot case) gets
           no bundle, as in real life: no finding, no proposal; the manifest lists it.

Bundle: {"block": {"level", "printed_total", "our_sum", "difference", "printing_unit", "difference_units", "member_count",
                   "hints", "hint_rows", "layout_rule_needed"},
         "rows": [{"i": row index, "k": member|this_total|total|neither, "cells": "<cells as printed, | between>", "fv": dollars or null,
                   "counted": times counted (member rows)}...], "rows_omitted": n}
The rows are the printed rows of the block's span (first member row of the block's own schedule to its total row) and the index
range 5 rows above and below, in page order. A span of more than MAX_FULL rows keeps full rows at both ends and, between, compact
rows (i, k, fv, counted; no cells) for member, total and position rows; headings between are left out (rows_omitted). A row a
computed hint names keeps its cells (both sets alike). A compact seeded row cannot be compared with its cells: see the baseline.
No fund name, no CIK, no accession, no context id, no production value, no expected answer, no seeded-case kind. The values are
the warehouse's (int_field_corrected, int_page_total_row), never production's. Fund names (the wrapper copies' entity_name) are
replaced by [fund] if a printed cell holds one.

Usage (from the repository root or from warehouse/):
  warehouse\\.venv\\Scripts\\python.exe warehouse\\scripts\\totals\\export_block_bundles.py <run folder> [--db FILE]
Use an empty or new run folder. A run's bundles must stay paired with its saved replies.
Self-check: for every bundle the sum of the counted member values equals the model's our_sum exactly (a mismatch stops the export).
ASCII output.
"""
import argparse
import csv
import decimal
import hashlib
import json
import os
import re
import statistics
import sys

import duckdb

WAREHOUSE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DEFAULT_DB = os.path.join(WAREHOUSE, "target", "warehouse.duckdb")
WRAPPERS = os.path.join(WAREHOUSE, "wrappers")
MARGIN = 5      # printed rows above the span and below the total row
MAX_FULL = 60   # a span of more rows than this is shown compact between its two ends
END_ROWS = 15   # full rows kept at each end of a long span
CASE_KINDS = ("drop", "duplicate", "change", "move")
EXPECTED_CAUSE = {"drop": "row_missing_from_data", "duplicate": "row_counted_twice", "move": "row_in_wrong_block"}
MANIFEST_COLUMNS = ["unit_key", "set", "source_id", "cik", "accession", "block_row_index", "block_context_id", "level", "status",
                    "difference", "difference_units", "case_kind", "role", "expected_cause", "expected_rows", "expected_note"]

D = decimal.Decimal


def num(v):
    """A JSON number: an integer when the value is whole, else a float; None stays None."""
    if v is None:
        return None
    if isinstance(v, D):
        return int(v) if v == v.to_integral_value() else float(v)
    return v


def unit_key(text):
    return hashlib.md5(text.encode("utf-8")).hexdigest()[:16]


def forbidden_terms():
    """The fund names and CIKs of the wrapper copies: names are redacted from cells, every term must be absent from a bundle."""
    names, ciks = [], []
    for fn in sorted(os.listdir(WRAPPERS)):
        if not re.fullmatch(r"\d{10}\.json", fn):
            continue
        with open(os.path.join(WRAPPERS, fn), encoding="utf-8") as fh:
            w = json.load(fh)
        ciks += [w["cik"], w["cik"].lstrip("0")]
        if w.get("entity_name"):
            names.append(w["entity_name"])
    return names, ciks


def forbidden_hits(text, names, ciks):
    """The forbidden terms found in a bundle's text: a fund name anywhere (any case), a CIK as a whole number (not inside a longer
    run of digits: a fair value such as 112877500 does not hold the CIK 1287750)."""
    low = text.lower()
    hits = [n for n in names if n.lower() in low]
    hits += [c for c in ciks if re.search(r"(?<!\d)%s(?!\d)" % re.escape(c), text)]
    return hits


def clean_cells(texts, names):
    parts = []
    for t in texts:
        s = (t or "").replace(chr(0xA0), " ").strip()
        if s in ("", "$"):
            continue
        for n in names:
            s = re.sub(re.escape(n), "[fund]", s, flags=re.I)
        parts.append(s)
    return " | ".join(parts)


def hint_text(hint_rows, ctx_row):
    """hint_rows without context ids: 'member <ctx>' becomes 'member row <i>' (the row the context is printed on). Also returns the
    row indexes a hint names on this block's page (member, scale member, position and total rows; not 'block row N', which names
    another block): those rows keep their printed cells even inside a compact span, in both sets alike."""
    out, named = [], set()
    for h in hint_rows or []:
        m = re.fullmatch(r"((?:scale )?member) (\S+)", h)
        if m:
            row = ctx_row.get(m.group(2))
            out.append("%s row %d" % (m.group(1), row) if row is not None else m.group(1))
            if row is not None:
                named.add(row)
            continue
        m = re.fullmatch(r"(above|below|inside) position (\S+) row (\d+)", h)
        if m:
            out.append("%s position row %s" % (m.group(1), m.group(3)))
            named.add(int(m.group(3)))
            continue
        m = re.fullmatch(r"(above|below|inside) total row (\d+)", h)
        if m:
            named.add(int(m.group(2)))
        out.append(h)
    return out, named


def fetch_members(con, accession, row_index):
    rows = con.execute("select member_kind, member_context_id, member_row_index, member_schedule_seq from int_block_member "
                       "where accession = ? and row_index = ? order by member_row_index, member_context_id", [accession, row_index]).fetchall()
    return [{"kind": r[0], "ctx": r[1], "row": r[2], "sched": r[3]} for r in rows]


def apply_case(entries, case, base_member, role):
    """The scenario's membership of one block: the case applied to a copy (as int_block_seeded_trial does)."""
    ctx = case["member_context_id"]
    out = list(entries)
    if case["kind"] == "drop" and role == "case_block":
        out = [e for e in out if not (e["kind"] == "position" and e["ctx"] == ctx)]
    elif case["kind"] == "duplicate" and role == "case_block":
        out = out + [dict(base_member)]
    elif case["kind"] == "move":
        if role == "case_block":
            out = [e for e in out if not (e["kind"] == "position" and e["ctx"] == ctx)]
        elif role == "target":
            out = out + [dict(base_member)]
    return out


def build(con, accession, row_index, schedule_seq, entries, check, case, names, layout_flag):
    """One bundle (dict) and its self-check figures. check holds the block's numbers (printed_total, our_sum, difference, ...)."""
    in_sched = [e["row"] for e in entries if e["row"] is not None and e["sched"] == schedule_seq]
    lo = min(in_sched + [row_index])
    hi = row_index
    view_lo, view_hi = lo - MARGIN, hi + MARGIN
    ctxs = sorted({e["ctx"] for e in entries})
    pos = con.execute("select pp.context_id, pp.row_index from int_page_position pp where pp.accession = ? and pp.placement_status = 'one_row' "
                      "and pp.row_index between ? and ?", [accession, view_lo, view_hi]).fetchall()
    pos_ctx = sorted({p[0] for p in pos})
    vals = {r[0]: r[1] for r in con.execute(
        "select context_id, cast(value as decimal(38,10)) from int_field_corrected where accession = ? and field = 'fair_value' "
        "and status in ('normalised', 'corrected') and list_contains(?, context_id)", [accession, sorted(set(ctxs) | set(pos_ctx))]).fetchall()}
    if case and case["kind"] == "change" and case["member_context_id"] in vals:
        vals[case["member_context_id"]] = vals[case["member_context_id"]] * case["factor"] + case["delta"]
    totals = con.execute("select context_id, row_index, printed_fair_value from int_page_total_row where accession = ? "
                         "and (row_index between ? and ? or list_contains(?, context_id))", [accession, view_lo, view_hi, ctxs]).fetchall()
    total_by_ctx = {t[0]: (t[1], t[2]) for t in totals}
    total_row_val = {t[1]: t[2] for t in totals}
    cells = {}
    for r, text in con.execute("select row_index, text from int_page_cell where accession = ? and row_index between ? and ? "
                               "order by row_index, cell_index", [accession, view_lo, view_hi]).fetchall():
        cells.setdefault(r, []).append(text)

    # the sum of the block as the scenario holds it, entry by entry
    our_sum = D(0)
    counted, member_val = {}, {}
    ctx_row = {}
    for e in entries:
        v = vals.get(e["ctx"]) if e["kind"] == "position" else (total_by_ctx[e["ctx"]][1] if e["ctx"] in total_by_ctx else None)
        e["value"] = v
        if v is not None:
            our_sum += v
        if e["row"] is not None:
            counted[e["row"]] = counted.get(e["row"], 0) + 1
            member_val.setdefault(e["row"], {})[e["ctx"]] = v
        ctx_row[e["ctx"]] = e["row"]
    pos_by_row = {}
    for c, r in pos:
        pos_by_row.setdefault(r, {})[c] = vals.get(c)

    def row_fv(i):
        if i == row_index:
            return check["printed_total"]
        if i in member_val:
            vs = [v for v in member_val[i].values() if v is not None]
            return sum(vs, D(0)) if vs else None
        if i in total_row_val:
            return total_row_val[i]
        if i in pos_by_row:
            vs = [v for v in pos_by_row[i].values() if v is not None]
            return sum(vs, D(0)) if vs else None
        return None

    def row_kind(i):
        if i == row_index:
            return "this_total"
        if i in counted:
            return "member"
        if i in total_row_val:
            return "total"
        return "neither"

    hints_shown, hinted = hint_text(check["hint_rows"], ctx_row)
    shown = sorted(cells)
    span = [i for i in shown if lo <= i <= hi]
    compact_from = None
    if len(span) > MAX_FULL:
        keep_full = set(span[:END_ROWS]) | set(span[-END_ROWS:]) | {row_index} | hinted
        compact_from = set(span) - keep_full
    rows, omitted = [], 0
    for i in shown:
        k = row_kind(i)
        entry = {"i": i, "k": k, "fv": num(row_fv(i))}
        if k == "member":
            entry["counted"] = counted[i]
        if compact_from is not None and i in compact_from:
            if k == "neither" and entry["fv"] is None:
                omitted += 1
                continue
        else:
            entry["cells"] = clean_cells(cells[i], names)
        rows.append(entry)
    bundle = {"block": {"level": check["level"], "printed_total": num(check["printed_total"]), "our_sum": num(our_sum),
                        "difference": num(our_sum - check["printed_total"]), "printing_unit": num(D(str(check["printing_unit"]))),
                        "difference_units": None, "member_count": len(entries), "hints": list(check["hints"] or ["none"]),
                        "hint_rows": hints_shown, "layout_rule_needed": layout_flag},
              "rows": rows, "rows_omitted": omitted}
    return bundle, our_sum, ctx_row


def reserve_run_folder(run):
    """Claim an empty run folder before exporting, without overwriting a prior run."""
    os.makedirs(run, exist_ok=True)
    if os.listdir(run):
        raise ValueError("run folder is not empty: %s" % run)
    os.mkdir(os.path.join(run, "bundles"))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("run_folder")
    ap.add_argument("--db", default=DEFAULT_DB)
    args = ap.parse_args()
    run = args.run_folder
    try:
        reserve_run_folder(run)
    except (ValueError, FileExistsError) as exc:
        print("STOP: %s" % exc)
        return 1
    names, ciks = forbidden_terms()
    con = duckdb.connect(args.db, read_only=True)
    manifest, sizes = [], {"real": [], "seeded": []}
    mismatches = 0

    def layout_of(accession, row_index):
        r = con.execute("select open_rule_id is not null or len(coalesce(add_rule_ids, [])) > 0 from int_block where accession = ? "
                        "and row_index = ?", [accession, row_index]).fetchone()
        return "yes" if r and r[0] else "no"

    def write(set_name, key, bundle):
        text = json.dumps(bundle, sort_keys=True, ensure_ascii=True, separators=(",", ":"))
        if forbidden_hits(text, names, ciks):
            sys.exit("STOP: forbidden term in bundle %s/%s" % (set_name, key))
        os.makedirs(os.path.join(run, "bundles", set_name), exist_ok=True)
        with open(os.path.join(run, "bundles", set_name, key + ".json"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        sizes[set_name].append(len(text))

    # real
    real = con.execute(
        "select f.finding_id, c.cik, c.accession, c.row_index, c.context_id, c.schedule_seq, c.level, c.filed_value, c.our_sum, c.difference, "
        "c.printing_unit, c.difference_units, c.hints, c.hint_rows, c.member_count from int_block_finding f join int_block_check c "
        "on c.block_id = f.finding_id where f.finding_kind = 'block_not_tied' order by f.finding_id").fetchall()
    cols = ["finding_id", "cik", "accession", "row_index", "context_id", "schedule_seq", "level", "printed_total", "our_sum", "difference",
            "printing_unit", "difference_units", "hints", "hint_rows", "member_count"]
    for r in real:
        c = dict(zip(cols, r))
        entries = fetch_members(con, c["accession"], c["row_index"])
        bundle, our_sum, _ = build(con, c["accession"], c["row_index"], c["schedule_seq"], entries, c, None, names,
                                   layout_of(c["accession"], c["row_index"]) == "yes")
        bundle["block"]["difference_units"] = num(D(str(c["difference_units"])))
        if our_sum != c["our_sum"] or len(entries) != c["member_count"]:
            mismatches += 1
            print("MISMATCH real %s: bundle sum %s model %s" % (c["finding_id"], our_sum, c["our_sum"]))
        key = unit_key(c["finding_id"])
        write("real", key, bundle)
        manifest.append({"unit_key": key, "set": "real", "source_id": c["finding_id"], "cik": c["cik"], "accession": c["accession"],
                         "block_row_index": c["row_index"], "block_context_id": c["context_id"], "level": c["level"],
                         "status": "not_tied", "difference": num(c["difference"]), "difference_units": num(D(str(c["difference_units"]))),
                         "case_kind": "", "role": "", "expected_cause": "", "expected_rows": "", "expected_note": ""})

    # seeded
    trial = con.execute(
        "select t.case_id, t.kind, t.cik, t.accession, t.member_context_id, t.case_block_context_id, t.case_target_context_id, "
        "t.block_context_id, t.row_index, t.level, t.factor, t.delta, t.actual_status, t.filed_value, t.our_sum, t.difference, "
        "t.printing_unit, t.actual_difference_units, t.actual_hints, t.actual_hint_rows, t.expected_note, c.schedule_seq, t.member_count "
        "from int_block_seeded_trial t join int_block_check c on c.accession = t.accession and c.row_index = t.row_index "
        "where t.in_expected and t.case_resolved order by t.case_id, t.row_index").fetchall()
    tcols = ["case_id", "kind", "cik", "accession", "member_context_id", "case_block_context_id", "case_target_context_id",
             "block_context_id", "row_index", "level", "factor", "delta", "status", "printed_total", "our_sum", "difference",
             "printing_unit", "difference_units", "hints", "hint_rows", "expected_note", "schedule_seq", "member_count"]
    not_bundled = []
    case_base = {}
    for r in trial:
        t = dict(zip(tcols, r))
        if t["status"] != "not_tied":
            not_bundled.append(t)
            continue
        cid = t["case_id"]
        if cid not in case_base:
            cb = con.execute("select row_index from int_block_check where accession = ? and context_id = ?",
                             [t["accession"], t["case_block_context_id"]]).fetchone()[0]
            base = [e for e in fetch_members(con, t["accession"], cb) if e["kind"] == "position" and e["ctx"] == t["member_context_id"]]
            if len(base) < 1:
                sys.exit("STOP: case %s: the seeded member is not a member of its block" % cid)
            case_base[cid] = base[0]
        base_member = case_base[cid]
        role = ("case_block" if t["block_context_id"] == t["case_block_context_id"]
                else "target" if t["block_context_id"] == t["case_target_context_id"] else "enclosing")
        entries = apply_case(fetch_members(con, t["accession"], t["row_index"]), t, base_member, role)
        case = {"kind": t["kind"], "member_context_id": t["member_context_id"], "factor": t["factor"], "delta": t["delta"]}
        bundle, our_sum, _ = build(con, t["accession"], t["row_index"], t["schedule_seq"], entries, t, case, names,
                                   layout_of(t["accession"], t["row_index"]) == "yes")
        bundle["block"]["difference_units"] = num(D(str(t["difference_units"])))
        if our_sum != t["our_sum"] or len(entries) != t["member_count"]:
            mismatches += 1
            print("MISMATCH seeded %s %s: bundle sum %s trial %s" % (cid, t["block_context_id"], our_sum, t["our_sum"]))
        key = unit_key(cid + "|" + t["block_context_id"])
        write("seeded", key, bundle)
        if t["kind"] == "change":
            cause = "value_wrong_scale" if t["factor"] == 1000 else "value_wrong_other"
        else:
            cause = EXPECTED_CAUSE[t["kind"]]
        manifest.append({"unit_key": key, "set": "seeded", "source_id": cid, "cik": t["cik"], "accession": t["accession"],
                         "block_row_index": t["row_index"], "block_context_id": t["block_context_id"], "level": t["level"],
                         "status": "not_tied", "difference": num(t["difference"]), "difference_units": num(D(str(t["difference_units"]))),
                         "case_kind": t["kind"], "role": role, "expected_cause": cause, "expected_rows": str(base_member["row"]),
                         "expected_note": t["expected_note"] or ""})
    for t in not_bundled:
        manifest.append({"unit_key": "", "set": "seeded_not_bundled", "source_id": t["case_id"], "cik": t["cik"],
                         "accession": t["accession"], "block_row_index": t["row_index"], "block_context_id": t["block_context_id"],
                         "level": t["level"], "status": t["status"], "difference": num(t["difference"]),
                         "difference_units": num(D(str(t["difference_units"]))) if t["difference_units"] is not None else "",
                         "case_kind": t["kind"], "role": "", "expected_cause": "cannot_tell", "expected_rows": "",
                         "expected_note": "the block still ties in its scenario (T7 blind spot): no finding, no bundle"})
    con.close()
    with open(os.path.join(run, "manifest.tsv"), "w", encoding="utf-8", newline="\n") as fh:
        w = csv.DictWriter(fh, fieldnames=MANIFEST_COLUMNS, delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(manifest)
    for s in ("real", "seeded"):
        z = sizes[s]
        if z:
            print("%s: %d bundles, characters min %d median %d max %d total %d" % (s, len(z), min(z), int(statistics.median(z)), max(z), sum(z)))
    print("seeded blocks not bundled (they tie in their scenario): %d" % len(not_bundled))
    print("self-check mismatches: %d" % mismatches)
    return 1 if mismatches else 0


if __name__ == "__main__":
    sys.exit(main())
