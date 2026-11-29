"""Writes the rate-text rules the owner accepted on 2026-11-26 into each fund's wrapper copy (text slice R phase 3).

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\text\\accepted_rules_to_wrappers.py [--check]

Reads target/warehouse.duckdb read-only (the verdicts of int_text_proposal_verdict after the phase 3 check fixes, the
legends of int_text_legend_rate, the seeds) and replaces, in warehouse/wrappers/<cik>.json, every `reading_rules` entry
whose target is `rate_text` with the entries computed here. Every other key and entry is kept as it is. Output is
sorted and deterministic; --check writes nothing and exits 1 if a wrapper would change.

What is accepted (docs/owner_review_text_rates_2026-11-26.md, "Owner's answers"); nothing else is written:
  rate_column  a column the verdicts accept by check (grade checked), or one the owner accepted: items 8 (reference-code
               columns), 9 (Ares Coupon as all-in rate), 10 (Blue Owl "Interest": rate terms) (grade owner).
               Share-of-net-assets columns are not rate columns and get no rule.
  rate_role    one number role of one shape in one column. accepted_by_check -> checked (evidence: the check and its
               counts); a floor (item 5) -> untested; a rare shape (under 5 positions, both orders agree, no tagged row
               and no leg identity differs; item 7) -> matches_few_rows when some tagged row matches, else untested;
               Blue Owl's code-free "#%" in "Interest" (item 11, no all-in tag) -> fixed_rate_pct, untested.
               Anything else (unstable, contradicted, a non-floor role with no check on a shape of 5+ positions) gets no
               rule and stays unread.
  rate_code    the fund's dated code table (items 2, 3): for each code printed in a ruled column and each rate a
               filing's own legend gives it alone, the first and last report date of those filings and the latest of
               them as evidence. Grade checked when a proposal for that code and rate is accepted by check, else owner
               (item 2 one rate over time, item 3 several). Item 4: L, P, E, S with no legend anywhere in the fund,
               where every stable proposal of the fund names one rate -> owner, undated. Item 13: "Base Rate" and
               "CAD Base Rate" -> their own reference_rate rows (no benchmark), owner.
  rate_text_not_a_code  item 13: "Equity plus", "Variable".
  rate_printed_wins     the BCRED 2022-09-30 finding: in filing 0001803498-22-000021, table 25, printed rows 826 to 835,
               the printed all-in rate wins over the tag (owner "as recommended").
Item 1 (a code that is a rate's own name) is the general rule of seed reference_rate, not a wrapper entry.
"""
import json
import re
import os
import sys

import duckdb

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
DB = os.path.join(WAREHOUSE, "target", "warehouse.duckdb")
WRAPPERS = os.path.join(WAREHOUSE, "wrappers")
CIKS = ["0001287750", "0001803498", "0001812554", "0001837532", "0001838126"]
REVIEW = "docs/owner_review_text_rates_2026-11-26.md"

OWNER_COLUMNS = {  # unit_key -> (column_holds, item)
    "1de53b4d55ea4050": ("all_in_rate", 9),
    "9ecddf9faf035680": ("reference_rate_code", 8),
    "501a2d64caadc662": ("reference_rate_code", 8),
    "aceeb6ccc5200e42": ("reference_rate_code", 8),
    "0dd66cba8d2b8641": ("rate_terms", 10),
}
FIXED_UNTESTED = {("25606633f0b6d5c8", "#%")}  # item 11, Blue Owl: no all-in tag to test it
WHOLE_COUPON_UNITS = {"1de53b4d55ea4050"}      # fix round 1 item 3: Ares "Coupon" (owner item 9)
NA_FIXED = [("010c6461a4a6ff27", "#%", "interest/ref.rate"),  # fix round 1 item 7: Blue Owl "Cash" beside "Ref. Rate"
            ("0429e10a0d4a5b47", "#%", "interest/ref.rate")]
COMMON_LETTERS = {"L", "P", "E", "S"}          # item 4
BASE_RATE_CODES = {"BASERATE": "Base Rate", "CADBASERATE": "CAD Base Rate"}  # item 13
NOT_A_CODE = {"EQUITYPLUS": "Equity plus", "VARIABLE": "Variable"}          # item 13
PRINTED_WINS = {"cik": "0001803498", "accession": "0001803498-22-000021", "table_index": 25, "first_row": 826,
                "last_row": 835}

# Task L0 fix round 2: the words that say the printed margin contains the PIK part. Whole words only (lower case):
# "incl" and "includes". "including", "inclusive" and the filer's misspelling "Inlcudes" are NOT matched: they are left
# unflagged (the number keeps only its pik_rate reading) rather than guessed to mean the same. Today only the misspelling
# occurs: "STIBOR+# (Inlcudes #% PIK)", 2 Apollo positions, left as they were before the flag existed.
INCLUDES_WORD = re.compile(r"\b(?:incl|includes)\b")
CASH_PLUS_WORDS = re.compile(r"\bcash plus\b")
MARGIN_ROLES = ("spread_pct", "spread_bps")


def pik_margin_mode(shape, role, number_index, shape_roles, column_holds, whole_coupon=False):
    """The `pik_margin` flag of a rate_role rule, or None. Only a `pik_rate_pct` number (not a whole-coupon one) can carry
    it. `shape_roles` is every (role, number_index) the shape has. The shape text alone cannot tell a margin that
    includes the PIK part from an all-in rate that does ("S+#% (incl #% PIK)" against "#% (incl #% PIK)" in an all-in
    column), so the margin role is required, and it must come BEFORE the PIK number:
      included  the shape says incl/includes and a margin role reads an earlier number of it
      also      the shape says "cash plus" and a margin role reads an earlier number of it, or the column holds
                pik_spread_or_rate (a PIK column beside the cash column)
    Whether a reference rate is read on the row is decided later, by the read model (constraint A1)."""
    if role != "pik_rate_pct" or whole_coupon:
        return None
    low = shape.lower()
    has_margin_before = any(r in MARGIN_ROLES and i < number_index for r, i in shape_roles)
    if has_margin_before and "pik" in low and INCLUDES_WORD.search(low):
        return "included"
    if has_margin_before and "pik" in low and CASH_PLUS_WORDS.search(low):
        return "also"
    if column_holds == "pik_spread_or_rate":
        return "also"
    return None


def q(con, sql):
    rel = con.execute(sql)
    cols = [d[0] for d in rel.description]
    return [dict(zip(cols, r)) for r in rel.fetchall()]


def owner(item, text=""):
    return f"owner 2026-11-26 item {item} ({REVIEW})" + (f": {text}" if text else "")


def column_rules(con):
    rows = q(con, """
        select v.unit_key, v.cik, v.proposal, v.verdict, v.checks_confirming, v.tag_tagged_rows, v.tag_dominant_field,
               v.tag_dominant_share, u.table_signature, u.header_signature, u.header_text, u.group_header_text
        from int_text_proposal_verdict v join int_text_column_unit u on u.unit_key = v.unit_key
        where v.proposal_kind = 'column' order by v.cik, v.unit_key""")
    out = {}
    for r in rows:
        holds = r["proposal"].split("|")[0]
        if r["unit_key"] in OWNER_COLUMNS:
            holds, item = OWNER_COLUMNS[r["unit_key"]]
            grade, ev = "owner", owner(item, f"column holds {holds}")
        elif r["verdict"] == "accepted_by_check" and holds != "pct_of_net_assets":
            grade = "checked"
            ev = (f"check column_tags: {r['tag_tagged_rows']} tagged rows, dominant tag {r['tag_dominant_field']} "
                  f"share {r['tag_dominant_share']:.3f}")
        else:
            continue
        out[r["unit_key"]] = r
        yield r["cik"], {
            "target": "rate_text", "action": "rate_column",
            "parameter": {"table_signature": r["table_signature"], "header_signature": r["header_signature"],
                          "header_text": r["header_text"], "column_holds": holds, "source_grade": grade},
            "evidence": ev + f" (unit {r['unit_key']})"}
    column_rules.units = out


def role_rules(con):
    units = column_rules.units
    shapes = q(con, """
        select unit_key, shape, verdict, positions, stable, nt_differs, leg_fail
        from int_text_proposal_verdict where proposal_kind = 'shape'""")
    shape_info = {(s["unit_key"], s["shape"]): s for s in shapes}
    roles = q(con, """
        select v.unit_key, v.cik, v.shape, v.number_index, v.role, v.verdict, v.reason, v.stable, v.checks_confirming,
               v.nt_compared, v.nt_equal, v.nt_differs, v.leg_fail, v.label_changed_by, v.positions
        from int_text_proposal_verdict v
        where v.proposal_kind = 'role' order by v.cik, v.unit_key, v.shape, v.number_index""")
    by_shape = {}
    for r in roles:
        by_shape.setdefault((r["unit_key"], r["shape"]), []).append(r)
    for (unit, shape), rs in sorted(by_shape.items()):
        if unit not in units:
            continue
        u = units[unit]
        info = shape_info[(unit, shape)]
        rare_clean = (info["positions"] < 5 and all(r["stable"] for r in rs)
                      and sum(r["nt_differs"] or 0 for r in rs) == 0 and sum(r["leg_fail"] or 0 for r in rs) == 0)
        # fix round 1 item 9: a shape with any unstable or contradicted role gets no rule at all (its floor included)
        broken = any(r["verdict"] in ("unstable", "contradicted", "contradicted_small") for r in rs)
        single = shape.count("#") == 1
        for r in rs:
            role = r["role"]
            extra = {}
            if (unit, shape) in FIXED_UNTESTED and r["number_index"] == 1:
                role, grade = "fixed_rate_pct", "untested"
                ev = owner(11, "no rate code and a single number: a fixed rate; the fund files no all-in rate tag, so "
                               "the equality check cannot run")
            elif broken or role in ("pct_of_net_assets", "other_number", "cannot_tell") or not r["stable"]:
                continue
            elif r["verdict"] == "accepted_by_check":
                grade = "checked"
                ev = (f"check {r['checks_confirming']}: {r['nt_equal']} of {r['nt_compared']} compared rows equal")
                if r["label_changed_by"]:
                    ev += "; label fixed_rate set by check fixed_rate_no_code, " + owner(11)
            elif r["label_changed_by"] and r["verdict"] == "needs_owner" and not (r["nt_differs"] or 0):
                # fix round 1 item 8: the fixed-rate check found every compared row equal to the all-in tag, on fewer
                # than 5 rows; the spread label it replaces is not kept (item 11), the few rows grade it (item 7)
                grade = "matches_few_rows"
                ev = (owner(11, "no rate code, the number equals the all-in tag on every compared row: a fixed rate")
                      + f"; check fixed_rate_no_code {r['nt_equal']} of {r['nt_compared']}, under the 5-row bar")
            elif role == "floor_pct" and r["verdict"] == "needs_owner":
                grade, ev = "untested", owner(5, "the number before the word Floor is the floor; no filer tags a "
                                                 "floor, so no check exists")
            elif rare_clean and r["verdict"] == "needs_owner":
                if r["nt_compared"]:
                    grade = "matches_few_rows"
                    ev = owner(7, f"rare shape ({info['positions']} positions); {r['nt_equal']} of "
                                  f"{r['nt_compared']} tagged rows match, under the 5-row bar")
                else:
                    grade = "untested"
                    ev = owner(7, f"rare shape ({info['positions']} positions); no tagged row to compare")
            else:
                continue
            if unit in WHOLE_COUPON_UNITS and role == "pik_rate_pct" and single:
                # fix round 1 item 3 (owner item 9, controller ruling): "10.00% PIK" in the all-in column is the whole
                # coupon paid in kind: the number is the all-in rate and the PIK rate; no cash rate is written
                extra["whole_coupon"] = True
                ev += "; whole coupon paid in kind: also the all-in rate, " + owner(9) + ", controller ruling fix round 1"
            # task L0 fix round 1 (controller rulings 5 and 6, owner 2026-11-27: the spread is three fields): the printed
            # PIK number is also the PIK margin (pik_spread) where a cash margin is printed with it; pik_rate stays as
            # read. See pik_margin_mode for the conditions.
            mode = pik_margin_mode(shape, role, r["number_index"], [(x["role"], x["number_index"]) for x in rs],
                                   u["proposal"].split("|")[0], whole_coupon="whole_coupon" in extra)
            if mode:
                extra["pik_margin"] = mode
                ev += ("; PIK number also the PIK margin (pik_spread), pik_margin " + mode
                       + ", owner 2026-11-27 spread ruling, controller rulings 5 and 6")
            yield r["cik"], {
                "target": "rate_text", "action": "rate_role",
                "parameter": dict({"table_signature": u["table_signature"], "header_signature": u["header_signature"],
                                   "shape": shape, "number_index": r["number_index"], "role": role,
                                   "source_grade": grade}, **extra),
                "evidence": ev + f" (unit {unit})"}
    # fix round 1 item 7 (owner item 11, Blue Owl ruling; controller ruling): a number in the "Cash" column on a row
    # whose "Ref. Rate" cell prints N/A is a fixed rate; the printed N/A is the evidence that no reference rate exists
    for unit, shape, cond_header in NA_FIXED:
        if unit not in units:
            continue
        u = units[unit]
        yield u["cik"], {
            "target": "rate_text", "action": "rate_role",
            "parameter": {"table_signature": u["table_signature"], "header_signature": u["header_signature"],
                          "shape": shape, "number_index": 1, "role": "fixed_rate_pct", "source_grade": "untested",
                          "condition_header_signature": cond_header, "condition_text": "N/A"},
            "evidence": owner(11, "a number with no reference rate is a fixed rate; the row's Ref. Rate cell prints "
                                  "N/A; no all-in tag, so untested") + f", controller ruling fix round 1 (unit {unit})"}


def code_rules(con):
    units = column_rules.units
    unit_list = ",".join(f"'{k}'" for k in sorted(units))
    printed = q(con, f"""
        select distinct cik, upper(replace(reference_rate_code, ' ', '')) as code_key, reference_rate_code as code
        from int_text_rate_proposed
        where field = 'reference_rate_code' and unit_key in ({unit_list})""")
    spelling = {}
    for p in printed:
        spelling.setdefault((p["cik"], p["code_key"]), set()).add(p["code"])
    legend = q(con, """
        select cik, code_key, rates[1] as rate, min(report_date) as first_date, max(report_date) as last_date,
               max_by(accession, report_date) as evidence_accession, count(*) as filings
        from int_text_legend_rate where verdict = 'one_rate' group by 1, 2, 3""")
    legend_any = {(r["cik"], r["code_key"]) for r in q(con, "select distinct cik, code_key from int_text_legend_rate")}
    accepted = {(r["cik"], r["code_key"], r["rate"]) for r in q(con, """
        select v.cik, upper(replace(v.code, ' ', '')) as code_key, c.rate_name as rate
        from int_text_proposal_verdict v
        join text_proposed_code c on c.unit_key = v.unit_key and c.code = v.code
        where v.proposal_kind = 'code' and v.verdict = 'accepted_by_check'""")}
    proposals = q(con, """
        select u.cik, upper(replace(c.code, ' ', '')) as code_key, c.rate_name, c.same_in_both_orders
        from text_proposed_code c join int_text_column_unit u on u.unit_key = c.unit_key""")
    names = {r["rate_name"].upper().replace(" ", ""): r["rate_name"]
             for r in q(con, "select rate_name from reference_rate")}
    n_rates = {}
    for r in legend:
        n_rates[(r["cik"], r["code_key"])] = n_rates.get((r["cik"], r["code_key"]), 0) + 1
    written = set()
    for r in sorted(legend, key=lambda x: (x["cik"], x["code_key"], str(x["first_date"]))):
        key = (r["cik"], r["code_key"])
        if key not in spelling:
            continue
        if (r["cik"], r["code_key"], r["rate"]) in accepted:
            grade = "checked"
            ev = f"check legend: the proposal for this code and rate is accepted; {r['filings']} filings' own legends"
        else:
            item = 3 if n_rates[key] > 1 else 2
            grade = "owner"
            ev = owner(item, f"{r['filings']} filings' own legends give this code this rate alone")
        written.add(key)
        yield r["cik"], {
            "target": "rate_text", "action": "rate_code",
            "parameter": {"code": sorted(spelling[key])[0], "rate": r["rate"],
                          "first_filing_date": str(r["first_date"]), "last_filing_date": str(r["last_date"]),
                          "evidence_accession": r["evidence_accession"], "source_grade": grade},
            "evidence": ev}
    for (cik, code_key), spells in sorted(spelling.items()):
        if (cik, code_key) in written:
            continue
        code = sorted(spells)[0]
        if code_key in BASE_RATE_CODES:
            yield cik, {"target": "rate_text", "action": "rate_code",
                        "parameter": {"code": code, "rate": BASE_RATE_CODES[code_key], "source_grade": "owner"},
                        "evidence": owner(13, "stored as printed; it names no single benchmark")}
        elif code_key in NOT_A_CODE:
            yield cik, {"target": "rate_text", "action": "rate_text_not_a_code",
                        "parameter": {"code": code, "source_grade": "owner"},
                        "evidence": owner(13, "not a rate code")}
        elif code_key in COMMON_LETTERS and (cik, code_key) not in legend_any and code_key not in names:
            named = {p["rate_name"] for p in proposals if p["cik"] == cik and p["code_key"] == code_key}
            stable = all(p["same_in_both_orders"] for p in proposals if p["cik"] == cik and p["code_key"] == code_key)
            if stable and len(named) == 1 and next(iter(named)) in names.values():
                yield cik, {"target": "rate_text", "action": "rate_code",
                            "parameter": {"code": code, "rate": next(iter(named)), "source_grade": "owner"},
                            "evidence": owner(4, "no legend in the fund; the fund's proposals name this rate in "
                                                 "every column, both orders")}


def printed_wins_rules():
    p = PRINTED_WINS
    yield p["cik"], {
        "target": "rate_text", "action": "rate_printed_wins", "accession": p["accession"],
        "parameter": {"field": "all_in_rate", "table_index": p["table_index"], "first_row": p["first_row"],
                      "last_row": p["last_row"], "source_grade": "owner"},
        "evidence": ("owner 2026-11-26 (BCRED 2022-09-30, as recommended): on printed rows 826 to 835 of this table "
                     "each interest-rate tag sits on its printed row but belongs to the investment of the row above "
                     "(filed layer: docs/baseline_text_rates_phase2_2026-11-26.md section 10.4); the ten rows are the "
                     "evidence. The printed all-in rate wins over the tag on these rows only. No page read by a person.")}


# Text slice L task L6: the label_split rules an agent proposed and the checks accepted (kind name). Each carries this text at the start of
# its evidence; scripts/text/label_split_rules_to_wrappers.py keeps entries that start with it (it replaces every other label_split entry),
# and this script replaces only these. The text is one definition in two files: pytests/test_name_rules_accepted.py checks they are equal.
AGENT_RULE_MARK = "Agent-proposed rule (text slice L task L6)."


RECORD_NAME = "accepted_rules.json"


def name_rules(con, run_id, units=None, owner_accepted=()):
    """(cik, wrapper entry) for each unit CHOSEN from the verdicts of run_id (int_text_name_proposal_verdict). Default: every unit whose
    verdict is accepted_by_check. `units`: only these unit keys; each must be accepted_by_check, or conflicts_with_accepted (the owner
    resolves a conflict by naming one unit); two named units that conflict with each other are an error, so are keys that are neither.
    The rule is the forward run's pattern with its cases; grade untested, or owner for a unit key in owner_accepted (the owner's acceptance
    once per fund and format; each key must be a chosen unit, else an error). Nothing else is written."""
    rows = con.execute(
        "select cik, unit_key, format_name, cast(valid_from as varchar), cast(valid_to as varchar), pattern, parts_json, separators_json, "
        "unit_positions, unit_cores, verdict, coalesce(conflicts_with, '') from int_text_name_proposal_verdict where run_id = ? "
        "and verdict in ('accepted_by_check', 'conflicts_with_accepted') order by cik, unit_key", [run_id]).fetchall()
    verdict = {r[1]: r[10] for r in rows}
    clash = {r[1]: set(k for k in r[11].split(",") if k) for r in rows}
    if units is None:
        chosen = {k for k, v in verdict.items() if v == "accepted_by_check"}
    else:
        chosen = set(units)
        unknown = sorted(chosen - set(verdict))
        if unknown:
            raise SystemExit(f"--units: not an accepted unit of run {run_id}: {', '.join(unknown)}")
        for k in sorted(chosen):
            both = sorted(clash[k] & chosen)
            if both:
                raise SystemExit(f"--units: {k} conflicts with {', '.join(both)}; name only one of them")
    bad_owner = sorted(set(owner_accepted) - chosen)
    if bad_owner:
        raise SystemExit(f"--owner-accepted: not a chosen accepted unit: {', '.join(bad_owner)}")
    for cik, unit_key, fmt, vfrom, vto, pattern, parts_json, seps_json, positions, cores, _v, _c in rows:
        if unit_key not in chosen:
            continue
        cases = con.execute(
            "select case_kind, label, parts_json from text_name_proposed_case where run_id = ? and unit_key = ? and run_order = 'fwd' "
            "order by case_kind, case_index", [run_id, unit_key]).fetchall()
        match = [{"label": label, "parts": json.loads(pj)} for kind, label, pj in cases if kind == "match"]
        no_match = [label for kind, label, pj in cases if kind == "no_match"]
        grade = "owner" if unit_key in set(owner_accepted) else "untested"
        evidence = (AGENT_RULE_MARK + f" Run {run_id}, unit {unit_key}: proposed twice (answer options forward and reversed); the two "
                    f"patterns cut every one of the unit's {cores} distinct labels ({positions} positions) the same way; its own cases hold; "
                    f"every label rebuilds; it agrees with the printed issuer on every position of every quarter; it makes no other label of "
                    f"the fund ambiguous or unparsed inside its dates. Agreement with the page is consistency, not correctness; no page was "
                    f"read by a person. Grade {grade}: a name pattern needs the owner's acceptance once per fund and format.")
        entry = {"target": "label_split", "action": "label_split",
                 "parameter": {"pattern": pattern, "parts": json.loads(parts_json), "separators": json.loads(seps_json), "format": fmt,
                               "source_grade": grade, "cases": match},
                 "valid_from": vfrom, "valid_to": vto, "evidence": evidence,
                 "label_examples_match": [c["label"] for c in match], "label_examples_no_match": no_match}
        yield cik, entry


def write_name_wrappers(entries, wrappers_dir, ciks, check=False):
    """Replace the agent-proposed label_split entries (evidence starts with AGENT_RULE_MARK) of each <cik>.json in wrappers_dir with
    entries[cik]; every other entry is kept where it is, and the new ones go after the last label_split entry. Each wrapper is run
    through the readings loader before anything is written. Returns 0 when done (or nothing to do), 1 in check mode when a wrapper
    would change; with 1 nothing is written."""
    sys.path.insert(0, WAREHOUSE)
    from readings_loader.wrappers import flatten

    changed, pending = False, []
    for cik in ciks:
        path = os.path.join(wrappers_dir, f"{cik}.json")
        with open(path, encoding="utf-8", newline="") as f:
            raw = f.read()
        wrapper = json.loads(raw)
        rules = wrapper.get("reading_rules", [])
        kept = [e for e in rules if not str(e.get("evidence", "")).startswith(AGENT_RULE_MARK)]
        at = max([i for i, e in enumerate(kept) if e.get("target") == "label_split"], default=len(kept) - 1) + 1
        new = sorted(entries.get(cik, []), key=lambda e: e["parameter"]["format"])
        wrapper["reading_rules"] = kept[:at] + new + kept[at:]
        flatten(cik, wrapper)  # the loader's own checks: dates, groups, examples, cases, no overlap of one format
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        print(cik, f"agent label_split {len(new)}")
        if text != raw:
            changed = True
            pending.append((path, text))
    if check:
        if changed:
            print("wrappers would change")
            return 1
        return 0
    for path, text in pending:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)
    return 0


GRADES = ("untested", "owner")
ENTRY_KEYS = {"target", "action", "parameter", "valid_from", "valid_to", "evidence", "label_examples_match", "label_examples_no_match"}
PARAM_KEYS = {"pattern", "parts", "separators", "format", "source_grade", "cases"}


def _read_items(path):
    """The units of an existing record as a list of items, unvalidated (freeze reads them to carry them over; read_record validates)."""
    with open(path, encoding="utf-8") as f:
        return json.load(f)["units"]


def freeze_record(con, run_id, path, units=None, owner_accepted=(), replace=False, retire=()):
    """Step 1 (needs the warehouse): write the accepted rules as DATA, the record `accepted_rules.json` of the run folder: run id and, for each
    chosen unit, its unit key, fund, whether the owner accepted it and the complete wrapper entry (pattern, parts, separators, cases, dates, grade,
    evidence). Without replace an existing record is never rewritten. With replace (fix round 2) every existing entry is CARRIED OVER, whatever the
    verdicts say now (a written rule's unit has left the worklist), the units chosen now are added, and an entry leaves the record only when named in
    `retire`; a retire key that is not in the record is an error. A freeze that would omit an existing entry without retiring it is an error. Returns
    (number of units in the record, carried over, retired keys)."""
    exists = os.path.exists(path)
    if exists and not replace:
        raise SystemExit(f"{path} exists: a frozen record is not rewritten (use --replace to add units, --retire KEY to retire one)")
    if retire and not (exists and replace):
        raise SystemExit("--retire needs an existing record and --replace")
    old = _read_items(path) if exists else []
    old_keys = {i["unit_key"] for i in old}
    unknown = sorted(set(retire) - old_keys)
    if unknown:
        raise SystemExit(f"--retire: not in the record: {', '.join(unknown)}")
    new = []
    for cik, e in name_rules(con, run_id, units, owner_accepted):
        key = e["parameter"]["format"][len("proposed_"):]
        if key not in old_keys:  # a unit already in the record keeps the entry it was frozen with
            new.append({"unit_key": key, "cik": cik, "owner_accepted": e["parameter"]["source_grade"] == "owner", "entry": e})
    kept = [i for i in old if i["unit_key"] not in set(retire)]
    items = sorted(kept + new, key=lambda i: i["unit_key"])
    omitted = old_keys - {i["unit_key"] for i in items} - set(retire)
    if omitted:
        raise SystemExit(f"the freeze would drop {', '.join(sorted(omitted))} from the record: retire a rule by name (--retire KEY)")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps({"run_id": run_id, "units": items}, indent=2, sort_keys=True, ensure_ascii=False) + "\n")
    return len(items), len(kept), sorted(set(retire))


def check_item(item):
    """Validate one record item; raises SystemExit naming the unit. Checks: the fields; the agent mark at the start of the evidence; the entry has
    the keys of a label_split entry; the grade is `untested`, or `owner` only with owner_accepted true (and untested only with it false); the unit key
    agrees with the format; and the readings loader accepts the entry (dates, groups, separators, cases, examples)."""
    key = item.get("unit_key", "?") if isinstance(item, dict) else "?"
    def bad(why):
        raise SystemExit(f"frozen record, unit {key}: {why}")
    if not isinstance(item, dict) or not {"unit_key", "cik", "entry", "owner_accepted"} <= set(item):
        bad("an item needs unit_key, cik, owner_accepted and entry")
    e = item["entry"]
    if not isinstance(e, dict) or set(e) != ENTRY_KEYS:
        bad("the entry does not have the keys of a label_split rule entry")
    if not str(e["evidence"]).startswith(AGENT_RULE_MARK):
        bad("the evidence does not start with the agent mark")
    if e["target"] != "label_split" or e["action"] != "label_split":
        bad("target and action must be label_split")
    p = e["parameter"]
    if not isinstance(p, dict) or set(p) != PARAM_KEYS:
        bad("the parameter does not have the keys of a label_split rule")
    if p["source_grade"] not in GRADES:
        bad(f"grade {p['source_grade']!r} is not one of {', '.join(GRADES)}")
    if (p["source_grade"] == "owner") != (item["owner_accepted"] is True):
        bad("grade owner needs owner_accepted true, and grade untested needs it false: an owner acceptance is recorded, not assumed")
    if p["format"] != "proposed_" + str(item["unit_key"]):
        bad("the format does not belong to this unit key")
    sys.path.insert(0, WAREHOUSE)
    from readings_loader.wrappers import LoadError, flatten
    try:
        flatten(str(item["cik"]), {"reading_rules": [e]})
    except LoadError as exc:
        bad(f"the readings loader refuses it: {str(exc)[:200]}")


def read_record(path):
    """Step 2 and later (no warehouse needed): {cik: [entry, ...]} from the frozen record, every item validated (check_item). Raises SystemExit if the
    record is missing, malformed or holds an item that fails."""
    if not os.path.exists(path):
        raise SystemExit(f"no frozen record {path}: run --freeze first")
    try:
        with open(path, encoding="utf-8") as f:
            record = json.load(f)
        items = record["units"]
        if not isinstance(record["run_id"], str) or not isinstance(items, list):
            raise ValueError
    except (ValueError, KeyError, TypeError):
        raise SystemExit(f"frozen record {path} is not a record (run_id and units)") from None
    entries, seen = {}, set()
    for item in items:
        check_item(item)
        if item["unit_key"] in seen:
            raise SystemExit(f"frozen record, unit {item['unit_key']}: listed twice")
        seen.add(item["unit_key"])
        entries.setdefault(item["cik"], []).append(item["entry"])
    return entries


def name_main():
    """Kind name. The order of the steps (the verdicts are not the source of what is written; the record is):
      1. verdicts exist (dbt build of the proposal models, evaluate_proposals.py --kind name);
      2. the owner names the units: ... --kind name --run-dir DIR --freeze [--units KEY[,KEY]] [--owner-accepted KEY[,KEY]] [--db FILE]
         writes DIR/accepted_rules.json from the verdicts (default: every accepted_by_check unit; --units: only these, and the owner's
         way to resolve a conflicts_with_accepted pair). Any unknown key, or two conflicting units, is an error. The record is not rewritten
         unless --replace, which CARRIES OVER every existing entry (a written rule's unit has left the verdicts) and adds the units chosen now;
         an entry leaves the record only when retired by name (--replace --retire KEY[,KEY]; an unknown key is an error);
      3. ... --kind name --run-dir DIR --check [--wrappers-dir DIR]: reads ONLY the record; exit 1 if a wrapper would change;
      4. the same without --check: replaces the agent-marked entries of each wrapper (evidence starting AGENT_RULE_MARK) with those of the
         record; every other entry stays. An agent entry the record lists is never removed, so a later --check, after the rule has made its unit
         leave the worklist and the verdicts no longer say accepted, still reports no change;
      5. load_readings.ps1, then the dbt build.
    THE FROZEN RECORD IS THE SOURCE OF TRUTH after acceptance: the verdicts are consulted only at --freeze. The reader (step 3 and 4) checks every
    entry: the agent mark at the start of the evidence; the keys of a label_split entry; grade `untested`, or `owner` only with owner_accepted true
    recorded for that unit (and `untested` only with false); the format agrees with the unit key; the readings loader's own validation (dates, groups,
    separators, cases, examples); no unit listed twice. A hand-edited or malformed entry is an error naming the unit, and nothing is written.
    A run folder or a record whose run id starts with 'fixture' is refused without --fixture, and a fixture run is never written to the default
    wrappers folder: pass --wrappers-dir (a scratch copy)."""
    def opt(name, default=None):
        return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
    run_dir = opt("--run-dir")
    if not run_dir:
        sys.exit("--run-dir DIR is required with --kind name")
    run_id = os.path.basename(os.path.normpath(run_dir))
    wrappers_dir = opt("--wrappers-dir", WRAPPERS)
    if run_id.startswith("fixture") and ("--fixture" not in sys.argv or os.path.abspath(wrappers_dir) == os.path.abspath(WRAPPERS)):
        sys.exit(f"{run_id} is a fixture run: pass --fixture and a scratch --wrappers-dir; it is never written to {WRAPPERS}")
    record = os.path.join(run_dir, RECORD_NAME)
    if "--freeze" in sys.argv:
        units = [k for k in (opt("--units", "") or "").split(",") if k] if "--units" in sys.argv else None
        owner = [k for k in (opt("--owner-accepted", "") or "").split(",") if k]
        con = duckdb.connect(opt("--db", DB), read_only=True)
        try:
            retire = [k for k in (opt("--retire", "") or "").split(",") if k]
            n, carried, retired = freeze_record(con, run_id, record, units, owner, replace="--replace" in sys.argv, retire=retire)
        finally:
            con.close()
        print(f"frozen {n} unit(s) into {record} (carried over {carried}; retired {', '.join(retired) if retired else 'none'})")
        return
    code = write_name_wrappers(read_record(record), wrappers_dir, CIKS, check="--check" in sys.argv)
    if code:
        sys.exit(code)


def main():
    if "--kind" in sys.argv and sys.argv[sys.argv.index("--kind") + 1] == "name":
        return name_main()
    check = "--check" in sys.argv
    con = duckdb.connect(DB, read_only=True)
    try:
        entries = {}
        for gen in (column_rules(con), role_rules(con), code_rules(con), printed_wins_rules()):
            for cik, e in gen:
                entries.setdefault(cik, []).append(e)
    finally:
        con.close()
    code = write_wrappers(entries, WRAPPERS, CIKS, check=check, accept="--accept-legend-change" in sys.argv)
    if code:
        sys.exit(code)


def write_wrappers(entries, wrappers_dir, ciks, check=False, accept=False):
    """Replace the rate_text entries of each <cik>.json in wrappers_dir with entries[cik]. Returns 0 when done (or
    nothing to do), 1 in check mode when a wrapper would change, 2 when a legend contradicts an existing code entry and
    accept is False; with 1 or 2 nothing is written."""
    order = {"rate_column": 0, "rate_role": 1, "rate_code": 2, "rate_text_not_a_code": 3, "rate_printed_wins": 4}
    changed = False
    conflicts = []
    pending = []
    for cik in ciks:
        path = os.path.join(wrappers_dir, f"{cik}.json")
        with open(path, encoding="utf-8", newline="") as f:
            raw = f.read()
        wrapper = json.loads(raw)
        old = [e for e in wrapper.get("reading_rules", []) if e.get("target") == "rate_text"]
        conflicts += legend_conflicts(cik, old, entries.get(cik, []))
        all_rules = wrapper.get("reading_rules", [])
        first = next((i for i, e in enumerate(all_rules) if e.get("target") == "rate_text"), len(all_rules))
        # the new rate_text block takes the place of the old one; other entries (for example label_marker, written by
        # other tasks) keep the positions they have: before the first old rate_text entry or after it
        before = [e for e in all_rules[:first] if e.get("target") != "rate_text"]
        after = [e for e in all_rules[first:] if e.get("target") != "rate_text"]
        new = sorted(entries.get(cik, []), key=lambda e: (order[e["action"]],
                                                          json.dumps(e["parameter"], sort_keys=True)))
        wrapper["reading_rules"] = before + new + after
        # keep the file's own escaping: a copy that holds raw non-ASCII text is written so, else everything is escaped
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        counts = {}
        for e in new:
            g = (e["action"], e["parameter"]["source_grade"])
            counts[g] = counts.get(g, 0) + 1
        print(cik, ", ".join(f"{a}/{g} {n}" for (a, g), n in sorted(counts.items())))
        if text != raw:
            changed = True
            pending.append((path, text))
    if conflicts and not accept:
        # fix round 1 item 4: a legend that contradicts an existing code entry surfaces; nothing is written
        print("legend change against the existing code table (nothing written; look at it, then rerun with "
              "--accept-legend-change):")
        for c in conflicts:
            print("  " + c)
        return 2
    if check:
        if changed:
            print("wrappers would change")
            return 1
        return 0
    for path, text in pending:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)
    return 0


def legend_conflicts(cik, old, new):
    """rate_code entries of the wrapper as it stands that the new table contradicts. Dated: a new entry for the same
    code whose dates overlap with another rate, or an old (code, rate) that is gone. Undated (fix round 2: the owner's
    item 4 and 13 entries, which hold at every date): any new entry for the same code with another rate, or the old
    (code, rate) gone. Extending a dated entry with the same rate (a new filing whose legend agrees) is no conflict."""
    def codes(entries):
        out = []
        for e in entries:
            p = e.get("parameter") or {}
            if e.get("action") == "rate_code":
                out.append((p["code"].upper().replace(" ", ""), p["rate"], p.get("first_filing_date") or "0000-01-01",
                            p.get("last_filing_date") or "9999-12-31"))
        return out
    o, n = codes(old), codes(new)
    found = []
    for code, rate, first, last in o:
        same = [x for x in n if x[0] == code and x[1] == rate]
        if not same:
            found.append(f"{cik} {code}={rate} {first}..{last}: no longer in the table")
        for c2, r2, f2, l2 in n:
            if c2 == code and r2 != rate and f2 <= last and first <= l2:
                found.append(f"{cik} {code}={rate} {first}..{last} overlaps new {code}={r2} {f2}..{l2}")
    return found


if __name__ == "__main__":
    main()
