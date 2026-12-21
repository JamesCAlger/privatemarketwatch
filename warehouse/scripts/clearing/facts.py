"""Every query the clearing loop makes against a build database (slice 7 Part 2, plan decision 2). Gates, the signature test and the
case folder read build databases only through these functions; none of them names a model.

Each query is a module-level constant Q_<NAME>, so check_schema can run them all against a database (the CI fixture build does, on
the fixture's real models: a renamed column fails CI). Every function takes a read-only connection (open_db) or two database paths
and returns plain Python. Dates are returned as YYYY-MM-DD text everywhere (cast in SQL: a timestamp cast to text has broken id
inputs three times, AGENTS.md). Nothing here writes to a database.
"""
from __future__ import annotations

import re
from pathlib import Path

import duckdb

# --- the queries --------------------------------------------------------------------------------------------------------------
# PARAMS gives each query's parameter kinds, for check_schema: text, number, limit (a row cap, run with 1), list (of text) or
# numbers (a list of whole numbers).

Q_FINDING = """
select f.finding_id, f."check", f.cik, cast(f.report_date as varchar) as report_date, f.summary, f.seen,
       a.field, a.reason_or_group, a.kind
from ledger_finding f
left join ledger_finding_attribute a on a.finding_id = f.finding_id
where f.finding_id = ?
"""

Q_FINDING_IDS = """
select finding_id from ledger_finding where cik = ?
"""

Q_CHECK_FINDINGS = """
select f.finding_id, r.accession, r.context_id
from ledger_finding f
left join ledger_finding_row r on r.finding_id = f.finding_id
where f.cik = ? and f."check" = ?
"""

Q_FINDING_ROWS = """
select distinct accession, context_id, cast(report_date as varchar) as report_date
from ledger_finding_row
where finding_id = ?
order by 1, 2, 3
"""

Q_OBSERVATION_ROWS = """
with k as (select unnest(?::varchar[]) as accession, unnest(?::varchar[]) as context_id)
select o.accession, o.context_id, o.cik, cast(o.report_date as varchar) as report_date, o.fair_value, o.issuer
from k join int_observation o on o.accession = k.accession and o.context_id = k.context_id
where o.cik = ?
order by 1, 2
"""

Q_CHANGED_FIELDS = """
select coalesce(b.accession, t.accession) as accession, coalesce(b.context_id, t.context_id) as context_id,
       cast(coalesce(b.report_date, t.report_date) as varchar) as report_date, coalesce(b.field, t.field) as field,
       b.value as b_value, b.value_num as b_num, cast(b.value_date as varchar) as b_date, b.status as b_status,
       t.value as t_value, t.value_num as t_num, cast(t.value_date as varchar) as t_date, t.status as t_status
from (select * from b.main.int_observation_field where cik = ?) b
full join (select * from t.main.int_observation_field where cik = ?) t
  on t.accession = b.accession and t.context_id = b.context_id and t.field = b.field
where b.value is distinct from t.value or b.value_num is distinct from t.value_num
   or b.value_date is distinct from t.value_date or b.status is distinct from t.status
order by 1, 2, 4
"""

Q_PUBLISHED_KEYS = """
select accession_number, src_context_id from wh_fact_observation where cik = ?
"""

Q_PUBLISHED_FAIR_VALUE = """
select cast(report_date as varchar) as report_date, sum(fair_value) as fair_value
from wh_fact_observation
where cik = ?
group by 1
order by 1
"""

Q_FIELD_AVERAGES = """
select cast(report_date as varchar) as report_date, avg(value_num) as average
from int_observation_field
where cik = ? and field = ?
group by 1
having avg(value_num) is not null
order by 1
"""

Q_TIED_BLOCKS = """
select accession, schedule_seq, row_index, block_key
from int_block_check
where cik = ? and status = 'ties'
"""

Q_ROW_POSITION = """
select table_index, row_index
from int_page_position
where accession = ? and context_id = ? and row_index is not null
order by row_index, table_index
limit 1
"""

Q_ROW_CELLS = """
select cells from stg_filed_document_row where accession = ? and row_index = ? order by cells
"""

Q_ROW_HEADINGS = """
select distinct heading_row_index, text
from int_position_heading
where accession = ? and context_id = ?
order by 1, 2
"""

Q_ROW_FOOTNOTES = """
select distinct pf.footnote_key, fp.label, fp.text
from int_position_footnote pf
left join int_footnote_printed fp on fp.accession = pf.accession and fp.footnote_key = pf.footnote_key
where pf.accession = ? and pf.context_id = ?
order by 1, 2, 3
"""

Q_ROW_TAGS = """
select distinct f.concept, f.value_text, cast(f.value_numeric as double) as value_numeric, f.unit_id, f.decimals,
       p.displayed_text, cast(p.scale as varchar) as scale
from stg_filed_fact f
left join stg_filed_fact_placement p on p.accession = f.accession and p.fact_id = f.fact_id
where f.accession = ? and f.context_id = ?
order by 1, 2, 6, 3, 4, 5, 7
"""

Q_FIELD_READ = """
select field, cast(value_filed as varchar) as value_filed, printed_text, unit, decimals
from int_field_read
where accession = ? and context_id = ?
order by 1, 2, 3, 4, 5
"""

Q_VALUE_BEFORE = """
select correction_field, value_before
from int_position_value_before
where accession = ? and context_id = ?
order by 1, 2
"""

Q_LOCATION_ROW = """
select array_to_string(cells, ' | ') from stg_filed_document_row where accession = ? and row_index = try_cast(? as integer)
"""

Q_LOCATION_FOOTNOTE = """
select text from int_footnote_printed where accession = ? and footnote_key = ? order by text limit 1
"""

Q_LOCATION_TEXT_BLOCK = """
select text from stg_filed_text_block where accession = ? and block_index = try_cast(? as integer)
"""

Q_FINDING_LOCATIONS = """
with r as (select distinct accession, context_id from ledger_finding_row where finding_id = ?)
select p.accession, 'row' as place, cast(p.row_index as varchar) as idx
from r join int_page_position p on p.accession = r.accession and p.context_id = r.context_id
where p.row_index is not null
union
select h.accession, 'row', cast(h.heading_row_index as varchar)
from r join int_position_heading h on h.accession = r.accession and h.context_id = r.context_id
where h.heading_row_index is not null
union
select f.accession, 'footnote', f.footnote_key
from r join int_position_footnote f on f.accession = r.accession and f.context_id = r.context_id
"""

Q_UNSURE_RULES = """
select rule_key from class_value_rule where basis = 'unsure' and list_contains(?, rule_key)
union
select rule_id from int_class_text_rule where nullif(unsure_other, '') is not null and list_contains(?, rule_id)
"""

Q_OBSERVATION_FULL = """
with k as (select unnest(?::varchar[]) as accession, unnest(?::varchar[]) as context_id)
select o.*
from k join int_observation o on o.accession = k.accession and o.context_id = k.context_id
where o.cik = ?
order by o.accession, o.context_id
"""

Q_FUND_ROWS = """
select *
from int_observation
where cik = ? and report_date = cast(? as date)
  and (? = '' or contains(lower(coalesce(issuer, '')), lower(?)))
order by accession, context_id
limit ?
"""

Q_FILING_TEXT_BLOCKS = """
select block_index, text
from stg_filed_text_block
where accession = ? and contains(lower(text), lower(?))
order by block_index
limit ?
"""

Q_FILING_FOOTNOTES = """
select distinct footnote_key, label, text
from int_footnote_printed
where accession = ? and contains(lower(text), lower(?))
order by footnote_key, label, text
limit ?
"""

Q_OBSERVATION_COLUMNS = """
select * from int_observation limit 0
"""

Q_REPORT_DATES = """
select distinct accession, cast(report_date as varchar) as report_date
from int_observation
where cik = ?
order by 1, 2
"""

# The case folder's per-row facts for many rows in one query each (row_page, row_tags, field_read and value_before, one row at a
# time, took about 3 minutes on a finding of 817 rows). The two list parameters are the accessions and the context ids, in pairs;
# a pytest pins each to the result of its one-row query.
_KEYS = "with k as (select unnest(?::varchar[]) as accession, unnest(?::varchar[]) as context_id)"

Q_ROWS_POSITION = _KEYS + """
select p.accession, p.context_id, p.table_index, p.row_index
from k join int_page_position p on p.accession = k.accession and p.context_id = k.context_id
where p.row_index is not null
qualify row_number() over (partition by p.accession, p.context_id order by p.row_index, p.table_index) = 1
"""

Q_ROWS_CELLS = """
with k as (select unnest(?::varchar[]) as accession, unnest(?::integer[]) as row_index)
select d.accession, d.row_index, d.cells
from k join stg_filed_document_row d on d.accession = k.accession and d.row_index = k.row_index
order by 1, 2, 3
"""

Q_ROWS_HEADINGS = _KEYS + """
select distinct h.accession, h.context_id, h.heading_row_index, h.text
from k join int_position_heading h on h.accession = k.accession and h.context_id = k.context_id
order by 1, 2, 3, 4
"""

Q_ROWS_FOOTNOTES = _KEYS + """
select distinct pf.accession, pf.context_id, pf.footnote_key, fp.label, fp.text
from k join int_position_footnote pf on pf.accession = k.accession and pf.context_id = k.context_id
left join int_footnote_printed fp on fp.accession = pf.accession and fp.footnote_key = pf.footnote_key
order by 1, 2, 3, 4, 5
"""

Q_ROWS_TAGS = _KEYS + """
select distinct f.accession, f.context_id, f.concept, f.value_text, cast(f.value_numeric as double) as value_numeric, f.unit_id,
       f.decimals, p.displayed_text, cast(p.scale as varchar) as scale
from k join stg_filed_fact f on f.accession = k.accession and f.context_id = k.context_id
left join stg_filed_fact_placement p on p.accession = f.accession and p.fact_id = f.fact_id
order by 1, 2, 3, 4, 8, 5, 6, 7, 9
"""

Q_ROWS_FIELD_READ = _KEYS + """
select r.accession, r.context_id, r.field, cast(r.value_filed as varchar) as value_filed, r.printed_text, r.unit, r.decimals
from k join int_field_read r on r.accession = k.accession and r.context_id = k.context_id
order by 1, 2, 3, 4, 5, 6, 7
"""

Q_ROWS_VALUE_BEFORE = _KEYS + """
select v.accession, v.context_id, v.correction_field, v.value_before
from k join int_position_value_before v on v.accession = k.accession and v.context_id = k.context_id
order by 1, 2, 3, 4
"""

# Every published field of the given rows, with its status, reason and rule (the signature test: question 5 compares a new value
# with the other fields of its row in the baseline; question 7 reads the trial's rules and reasons of the changed rows).
Q_ROWS_FIELDS = _KEYS + """
select o.accession, o.context_id, o.field, o.value, o.value_num, cast(o.value_date as varchar) as value_date, o.status, o.reason,
       o.rule_id
from k join int_observation_field o on o.accession = k.accession and o.context_id = k.context_id
order by 1, 2, 3
"""

# Q_FINDING_LOCATIONS for given (accession, context_id) rows instead of a finding's rows (gate F9: a fix line's own row is the row
# set its quote must be about). A pytest pins the two to the same result on the same rows.
Q_ROWS_LOCATIONS = _KEYS + """
select p.accession, 'row' as place, cast(p.row_index as varchar) as idx
from k join int_page_position p on p.accession = k.accession and p.context_id = k.context_id
where p.row_index is not null
union
select h.accession, 'row', cast(h.heading_row_index as varchar)
from k join int_position_heading h on h.accession = k.accession and h.context_id = k.context_id
where h.heading_row_index is not null
union
select f.accession, 'footnote', f.footnote_key
from k join int_position_footnote f on f.accession = k.accession and f.context_id = k.context_id
"""

# Every position that one place of a filing belongs to, and as what: its printed row (printed_row), a heading above it (heading) or
# a linked footnote (footnote). Headings are stored as row places, so one row place can be a printed row of one position and a
# heading of others. Parameters: (accession, where, index) three times. A text block belongs to no position.
Q_LOCATION_POSITIONS = """
select distinct context_id, kind from (
    select context_id, 'printed_row' as kind from int_page_position
    where accession = ? and ? = 'row' and row_index = try_cast(? as integer)
    union all
    select context_id, 'heading' from int_position_heading
    where accession = ? and ? = 'row' and heading_row_index = try_cast(? as integer)
    union all
    select context_id, 'footnote' from int_position_footnote
    where accession = ? and ? = 'footnote' and footnote_key = ?
) x
order by 1, 2
"""

# Read from a filed-layer parquet file, not a build database: check_schema does not run it (the fixture has no such file); a pytest
# runs it on a small file.
SQL_FILED_ROWS = """
select row_index, table_index, cells
from read_parquet(?)
where row_index between ? and ?
order by row_index
limit ?
"""

PARAMS = {
    "Q_FINDING": ("text",),
    "Q_FINDING_IDS": ("text",),
    "Q_FINDING_ROWS": ("text",),
    "Q_CHECK_FINDINGS": ("text", "text"),
    "Q_OBSERVATION_ROWS": ("list", "list", "text"),
    "Q_CHANGED_FIELDS": ("text", "text"),
    "Q_PUBLISHED_KEYS": ("text",),
    "Q_PUBLISHED_FAIR_VALUE": ("text",),
    "Q_FIELD_AVERAGES": ("text", "text"),
    "Q_TIED_BLOCKS": ("text",),
    "Q_ROW_POSITION": ("text", "text"),
    "Q_ROW_CELLS": ("text", "number"),
    "Q_ROW_HEADINGS": ("text", "text"),
    "Q_ROW_FOOTNOTES": ("text", "text"),
    "Q_ROW_TAGS": ("text", "text"),
    "Q_FIELD_READ": ("text", "text"),
    "Q_VALUE_BEFORE": ("text", "text"),
    "Q_LOCATION_ROW": ("text", "text"),
    "Q_LOCATION_FOOTNOTE": ("text", "text"),
    "Q_LOCATION_TEXT_BLOCK": ("text", "text"),
    "Q_FINDING_LOCATIONS": ("text",),
    "Q_UNSURE_RULES": ("list", "list"),
    "Q_OBSERVATION_FULL": ("list", "list", "text"),
    "Q_FUND_ROWS": ("text", "text", "text", "text", "limit"),
    "Q_FILING_TEXT_BLOCKS": ("text", "text", "limit"),
    "Q_FILING_FOOTNOTES": ("text", "text", "limit"),
    "Q_OBSERVATION_COLUMNS": (),
    "Q_REPORT_DATES": ("text",),
    "Q_ROWS_POSITION": ("list", "list"),
    "Q_ROWS_CELLS": ("list", "numbers"),
    "Q_ROWS_HEADINGS": ("list", "list"),
    "Q_ROWS_FOOTNOTES": ("list", "list"),
    "Q_ROWS_TAGS": ("list", "list"),
    "Q_ROWS_FIELD_READ": ("list", "list"),
    "Q_ROWS_VALUE_BEFORE": ("list", "list"),
    "Q_ROWS_FIELDS": ("list", "list"),
    "Q_ROWS_LOCATIONS": ("list", "list"),
    "Q_LOCATION_POSITIONS": ("text",) * 9,
}

WHERE = {"row": Q_LOCATION_ROW, "footnote": Q_LOCATION_FOOTNOTE, "text_block": Q_LOCATION_TEXT_BLOCK}


# --- helpers ------------------------------------------------------------------------------------------------------------------

def open_db(path) -> duckdb.DuckDBPyConnection:
    """A read-only connection to the build database at path."""
    return duckdb.connect(str(path), read_only=True)


def _dicts(cur) -> list[dict]:
    names = [d[0] for d in cur.description]
    return [dict(zip(names, row)) for row in cur.fetchall()]


def sql_text(value) -> str:
    """value as a SQL string literal: in single quotes, a single quote doubled. ATTACH takes no parameter, so a path goes into
    the SQL text through this."""
    return "'" + str(value).replace("'", "''") + "'"


def _attach_both(base_db, trial_db) -> duckdb.DuckDBPyConnection:
    con = duckdb.connect()
    try:
        con.execute(f"attach {sql_text(Path(base_db).as_posix())} as b (read_only)")
        con.execute(f"attach {sql_text(Path(trial_db).as_posix())} as t (read_only)")
    except Exception:
        con.close()
        raise
    return con


# --- the facts ----------------------------------------------------------------------------------------------------------------

def finding(con, finding_id) -> dict | None:
    """The ledger finding and its attributes: finding_id, check, cik, report_date, summary, seen, field, reason_or_group, kind."""
    rows = _dicts(con.execute(Q_FINDING, [finding_id]))
    return rows[0] if rows else None


def finding_ids(con, cik) -> set[str]:
    """The ids of every ledger finding of the fund."""
    return {r[0] for r in con.execute(Q_FINDING_IDS, [cik]).fetchall()}


def check_findings(con, cik, check) -> dict[str, set[tuple]]:
    """Every finding of one check for the fund: finding_id to the set of its (accession, context_id) rows (an empty set for a
    finding with no rows). Gate F4 uses it to see the same problem come back under a new id."""
    out: dict[str, set[tuple]] = {}
    for fid, accession, context_id in con.execute(Q_CHECK_FINDINGS, [cik, check]).fetchall():
        rows = out.setdefault(fid, set())
        if accession is not None:
            rows.add((accession, context_id))
    return out


def finding_rows(con, finding_id) -> list[dict]:
    """The finding's position rows (ledger_finding_row): accession, context_id, report_date, sorted."""
    return _dicts(con.execute(Q_FINDING_ROWS, [finding_id]))


def observation_rows(con, cik, keys) -> list[dict]:
    """int_observation rows of the fund for the (accession, context_id) keys: accession, context_id, cik, report_date, fair_value,
    issuer."""
    accessions, contexts = _pairs(keys)
    if not accessions:
        return []
    return _dicts(con.execute(Q_OBSERVATION_ROWS, [accessions, contexts, cik]))


def changed_fields(base_db, trial_db, cik) -> list[dict]:
    """Every (row, field) of int_observation_field whose value, number, date or status differs between the two builds, a row on one
    side only included: accession, context_id, report_date, field, before, after (each a dict of value, value_num, value_date,
    status; all None on the side that has no row)."""
    con = _attach_both(base_db, trial_db)
    try:
        rows = _dicts(con.execute(Q_CHANGED_FIELDS, [cik, cik]))
    finally:
        con.close()
    out = []
    for r in rows:
        out.append({
            "accession": r["accession"], "context_id": r["context_id"], "report_date": r["report_date"], "field": r["field"],
            "before": {"value": r["b_value"], "value_num": r["b_num"], "value_date": r["b_date"], "status": r["b_status"]},
            "after": {"value": r["t_value"], "value_num": r["t_num"], "value_date": r["t_date"], "status": r["t_status"]},
        })
    return out


def published_keys(con, cik) -> set[tuple]:
    """The (accession, context_id) of every published position of the fund (wh_fact_observation)."""
    return {(a, c) for a, c in con.execute(Q_PUBLISHED_KEYS, [cik]).fetchall()}


def published_fair_value(con, cik) -> dict[str, float]:
    """Report date (YYYY-MM-DD) to the fund's published fair value summed (wh_fact_observation)."""
    return {d: (float(v) if v is not None else None) for d, v in con.execute(Q_PUBLISHED_FAIR_VALUE, [cik]).fetchall()}


def field_averages(con, cik, field) -> dict[str, float]:
    """Report date (YYYY-MM-DD) to avg(value_num) of the field over the fund's rows of int_observation_field. Dates with no number
    are left out (a text field gives an empty dict)."""
    return {d: float(v) for d, v in con.execute(Q_FIELD_AVERAGES, [cik, field]).fetchall()}


def tied_blocks(con, cik) -> set[tuple]:
    """(accession, schedule_seq, row_index, block_key) of the fund's blocks of int_block_check with status 'ties'."""
    return {(a, int(s) if s is not None else None, r, k) for a, s, r, k in con.execute(Q_TIED_BLOCKS, [cik]).fetchall()}


def row_page(con, accession, context_id) -> dict:
    """The printed row of a position: table_index, row_index, cells (list of text), headings (row_index, text) and linked
    footnotes (footnote_key, label, text). A position not placed on the page has table_index and row_index None and no cells."""
    pos = con.execute(Q_ROW_POSITION, [accession, context_id]).fetchone()
    table_index, row_index = pos if pos else (None, None)
    cells = []
    if row_index is not None:
        got = con.execute(Q_ROW_CELLS, [accession, row_index]).fetchone()
        cells = list(got[0]) if got and got[0] is not None else []
    headings = [{"row_index": i, "text": t} for i, t in con.execute(Q_ROW_HEADINGS, [accession, context_id]).fetchall()]
    footnotes = _dicts(con.execute(Q_ROW_FOOTNOTES, [accession, context_id]))
    return {"table_index": table_index, "row_index": row_index, "cells": cells, "headings": headings, "footnotes": footnotes}


def row_tags(con, accession, context_id) -> list[dict]:
    """The filed tags of the context: concept, value_text, value_numeric, unit_id, decimals, displayed_text, scale (one row per
    placement; a tag with no placement has displayed_text and scale None)."""
    return _dicts(con.execute(Q_ROW_TAGS, [accession, context_id]))


def field_read(con, accession, context_id) -> dict[str, dict]:
    """Field to its read (int_field_read): value_filed (exact decimal text), printed_text, unit, decimals."""
    out = {}
    for r in _dicts(con.execute(Q_FIELD_READ, [accession, context_id])):
        out[r.pop("field")] = r
    return out


def value_before(con, accession, context_id) -> dict[str, str]:
    """correction_field to the value a warehouse correction would replace (int_position_value_before). '(empty)' where the position
    is read but nothing is read for the field. A position whose value is not known (published, not a filed position, not yet a
    correction target) has no key at all: the result is empty, and no field of it can be corrected by a warehouse correction yet."""
    return {f: v for f, v in con.execute(Q_VALUE_BEFORE, [accession, context_id]).fetchall()}


def location_text(con, accession, where, index) -> str | None:
    """The text at one place of the filing: a schedule row (cells joined by ' | '), a printed footnote or a text block. index is
    text (a row_index, a footnote_key or a block_index). None where the place does not exist."""
    if where not in WHERE:
        raise ValueError("location_text: where must be one of %s, not %r" % (sorted(WHERE), where))
    got = con.execute(WHERE[where], [accession, str(index)]).fetchone()
    return got[0] if got else None


def finding_locations(con, finding_id) -> set[tuple]:
    """(accession, where, index) of the printed rows, headings (as rows) and linked footnotes of the finding's position rows."""
    return {(a, w, i) for a, w, i in con.execute(Q_FINDING_LOCATIONS, [finding_id]).fetchall()}


def row_locations(con, keys) -> set[tuple]:
    """finding_locations for the given (accession, context_id) rows: (accession, where, index) of their printed rows, headings (as
    rows) and linked footnotes. No keys: an empty set."""
    accessions, contexts = _pairs(keys)
    if not accessions:
        return set()
    return {(a, w, i) for a, w, i in con.execute(Q_ROWS_LOCATIONS, [accessions, contexts]).fetchall()}


def location_positions(con, accession, where, index) -> dict[str, set[str]]:
    """context_id -> the kinds (printed_row, heading, footnote) of every position of the filing that the place (accession, where,
    index) belongs to. One query whatever the number of positions. A text block, or a place that does not exist, gives {}."""
    args = [str(accession), str(where), str(index)] * 3
    out: dict[str, set[str]] = {}
    for context_id, kind in con.execute(Q_LOCATION_POSITIONS, args).fetchall():
        out.setdefault(context_id, set()).add(kind)
    return out


def unsure_rules(con, rule_ids) -> set[str]:
    """The ids among rule_ids that are a class_value_rule key with basis 'unsure' or a class text rule with an unsure_other."""
    ids = sorted({str(r) for r in rule_ids if r is not None})
    if not ids:
        return set()
    return {r[0] for r in con.execute(Q_UNSURE_RULES, [ids, ids]).fetchall()}


def _plain(value):
    """A value of a result row as JSON-safe plain Python: dates as YYYY-MM-DD text, other non-JSON types as text."""
    if value is None or isinstance(value, (str, int, float, bool)):
        return value
    if hasattr(value, "isoformat"):
        return value.isoformat()[:10] if type(value).__name__ == "date" else str(value)
    if isinstance(value, (list, tuple)):
        return [_plain(v) for v in value]
    return str(value)


def _plain_rows(cur) -> list[dict]:
    return [{k: _plain(v) for k, v in r.items()} for r in _dicts(cur)]


def observation_full(con, cik, keys) -> list[dict]:
    """Every column of int_observation for the fund's (accession, context_id) keys, sorted; dates as YYYY-MM-DD text."""
    accessions, contexts = _pairs(keys)
    if not accessions:
        return []
    return _plain_rows(con.execute(Q_OBSERVATION_FULL, [accessions, contexts, cik]))


def fund_rows(con, cik, report_date, issuer_contains="", limit=200) -> list[dict]:
    """The fund's int_observation rows at one report date (YYYY-MM-DD), every column, optionally only issuers containing the text
    (case ignored); at most limit rows."""
    text = issuer_contains or ""
    return _plain_rows(con.execute(Q_FUND_ROWS, [cik, report_date, text, text, int(limit)]))


def filing_text(con, accession, contains, limit=20) -> list[dict]:
    """Text blocks, then printed footnotes, of the filing whose text contains the given text (case ignored): at most limit in all.
    Each: where ('text_block' or 'footnote'), index (text), label (footnotes only, else None), text."""
    out = []
    for i, t in con.execute(Q_FILING_TEXT_BLOCKS, [accession, contains, int(limit)]).fetchall():
        out.append({"where": "text_block", "index": str(i), "label": None, "text": t})
    room = int(limit) - len(out)
    if room > 0:
        for k, label, t in con.execute(Q_FILING_FOOTNOTES, [accession, contains, room]).fetchall():
            out.append({"where": "footnote", "index": str(k), "label": label, "text": t})
    return out


def observation_columns(con) -> list[str]:
    """The column names of int_observation, in model order."""
    return [d[0] for d in con.execute(Q_OBSERVATION_COLUMNS).description]


def report_dates(con, cik) -> dict[str, str]:
    """Accession to its report date (YYYY-MM-DD) for every filing of the fund with a published position (int_observation). An
    accession with two report dates is a ValueError (the converter needs one)."""
    out: dict[str, str] = {}
    for accession, date in con.execute(Q_REPORT_DATES, [cik]).fetchall():
        if accession in out and out[accession] != date:
            raise ValueError(f"accession {accession} has two report dates: {out[accession]}, {date}")
        out[accession] = date
    return out


def _pairs(keys) -> tuple[list, list]:
    keys = sorted({(str(a), str(c)) for a, c in keys})
    return [a for a, _ in keys], [c for _, c in keys]


def _grouped(con, sql, keys) -> dict[tuple, list[dict]]:
    """Result rows of a Q_ROWS_* query grouped by (accession, context_id), with those two columns taken out."""
    out: dict[tuple, list[dict]] = {}
    accessions, contexts = _pairs(keys)
    if not accessions:
        return out
    for r in _dicts(con.execute(sql, [accessions, contexts])):
        out.setdefault((r.pop("accession"), r.pop("context_id")), []).append(r)
    return out


def rows_page(con, keys) -> dict[tuple, dict]:
    """row_page for many (accession, context_id) keys at once: key to the same dict row_page gives. Every key is in the result."""
    keys = sorted({(str(a), str(c)) for a, c in keys})
    placed = {k: v[0] for k, v in _grouped(con, Q_ROWS_POSITION, keys).items()}
    cells = {}
    wanted = sorted({(a, p["row_index"]) for (a, _), p in placed.items()})
    if wanted:
        for a, i, c in con.execute(Q_ROWS_CELLS, [[w[0] for w in wanted], [int(w[1]) for w in wanted]]).fetchall():
            cells.setdefault((a, i), list(c) if c is not None else [])
    headings = _grouped(con, Q_ROWS_HEADINGS, keys)
    footnotes = _grouped(con, Q_ROWS_FOOTNOTES, keys)
    out = {}
    for k in keys:
        p = placed.get(k, {"table_index": None, "row_index": None})
        out[k] = {"table_index": p["table_index"], "row_index": p["row_index"],
                  "cells": cells.get((k[0], p["row_index"]), []) if p["row_index"] is not None else [],
                  "headings": [{"row_index": h["heading_row_index"], "text": h["text"]} for h in headings.get(k, [])],
                  "footnotes": footnotes.get(k, [])}
    return out


def rows_tags(con, keys) -> dict[tuple, list[dict]]:
    """row_tags for many keys at once: key to the same list row_tags gives (an empty list where the context has no tag)."""
    got = _grouped(con, Q_ROWS_TAGS, keys)
    return {k: got.get(k, []) for k in sorted({(str(a), str(c)) for a, c in keys})}


def rows_field_read(con, keys) -> dict[tuple, dict[str, dict]]:
    """field_read for many keys at once: key to the same dict field_read gives."""
    got = _grouped(con, Q_ROWS_FIELD_READ, keys)
    out = {}
    for k in sorted({(str(a), str(c)) for a, c in keys}):
        out[k] = {r.pop("field"): r for r in got.get(k, [])}
    return out


def rows_value_before(con, keys) -> dict[tuple, dict[str, str]]:
    """value_before for many keys at once: key to the same dict value_before gives. A position whose value is not known has an
    empty dict (no key for any field), never '(empty)'."""
    got = _grouped(con, Q_ROWS_VALUE_BEFORE, keys)
    return {k: {r["correction_field"]: r["value_before"] for r in got.get(k, [])} for k in sorted({(str(a), str(c)) for a, c in keys})}


def rows_fields(con, keys) -> dict[tuple, dict[str, dict]]:
    """Every published field of many (accession, context_id) keys: key to {field: {value, value_num, value_date (YYYY-MM-DD),
    status, reason, rule_id}}. A key with no published field has an empty dict."""
    got = _grouped(con, Q_ROWS_FIELDS, keys)
    out = {}
    for k in sorted({(str(a), str(c)) for a, c in keys}):
        out[k] = {r.pop("field"): r for r in got.get(k, [])}
    return out


def filed_document_rows(parquet_path, row_from, row_to, limit=200) -> list[dict]:
    """Rows row_from..row_to of a filed-layer document_row parquet file: row_index, table_index, cells (list of text)."""
    con = duckdb.connect()
    try:
        cur = con.execute(SQL_FILED_ROWS, [Path(parquet_path).as_posix(), int(row_from), int(row_to), int(limit)])
        return _plain_rows(cur)
    finally:
        con.close()


# --- the contract check -------------------------------------------------------------------------------------------------------

def queries() -> dict[str, str]:
    """Every Q_* constant of this module, by name."""
    return {k: v for k, v in globals().items() if k.startswith("Q_") and isinstance(v, str)}


def _tables(sql) -> list[str]:
    names = re.findall(r"\b(?:from|join)\s+(?:[bt]\.main\.)?\"?([a-z_][a-z0-9_]*)", sql)
    return sorted({n for n in names if n not in ("r", "k")})  # CTE names, not models


def check_schema(db_path) -> list[str]:
    """Runs every query against the database at db_path with arguments that match nothing ('~none~' for text, -1 for numbers,
    ['~none~'] for lists). Returns one error per failing query, "<query name> [tables]: <error>"; empty when all run. A database
    file that is missing or cannot be opened read-only is one error entry ("database: ..."), never an exception."""
    errors = []
    if not Path(db_path).is_file():
        return [f"database: {db_path} is not a file"]
    try:
        open_db(db_path).close()
    except Exception as exc:  # noqa: BLE001 - reported, not raised
        return [f"database: {db_path} cannot be opened read-only: {type(exc).__name__}: {exc}".replace("\n", " ")]
    texts = {"text": "~none~", "number": -1, "limit": 1, "list": ["~none~"], "numbers": [-1]}
    missing = sorted(set(queries()) - set(PARAMS))
    for name in missing:
        errors.append(f"{name}: no entry in PARAMS")
    for name, sql in sorted(queries().items()):
        if name in missing:
            continue
        args = [texts[k] for k in PARAMS[name]]
        try:
            con = _attach_both(db_path, db_path) if name == "Q_CHANGED_FIELDS" else open_db(db_path)
        except Exception as exc:  # noqa: BLE001 - reported, not raised
            errors.append(f"{name}: cannot open the database: {type(exc).__name__}: {exc}".replace("\n", " "))
            continue
        try:
            con.execute(sql, args).fetchall()
        except Exception as exc:  # noqa: BLE001 - every failure is reported, none raised
            errors.append(f"{name} [{', '.join(_tables(sql))}]: {type(exc).__name__}: {exc}".replace("\n", " "))
        finally:
            con.close()
    return errors
