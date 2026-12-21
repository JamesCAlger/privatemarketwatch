"""Small build databases for the clearing pytests. Each table has only the columns scripts/clearing/facts.py reads; the CI
fixture build checks those columns against the real models (facts.check_schema).

Column types follow the full build of 2026-12-18 where facts.py depends on them: stg_filed_document_row.cells is varchar[],
stg_filed_fact.decimals varchar, int_page_position.row_index integer, int_footnote_printed.label integer and
stg_filed_fact_placement.scale varchar (the real models; the plan had label varchar and scale integer)."""
from pathlib import Path

import duckdb

TABLES = {
    "ledger_finding": "finding_id varchar, \"check\" varchar, cik varchar, report_date date, summary varchar, seen varchar",
    "ledger_finding_attribute": "finding_id varchar, \"check\" varchar, field varchar, reason_or_group varchar, kind varchar",
    "ledger_finding_row": "finding_id varchar, \"check\" varchar, cik varchar, accession varchar, context_id varchar, report_date date",
    "int_observation_field": "accession varchar, context_id varchar, cik varchar, report_date date, field varchar, value varchar, "
                             "value_num double, value_date date, status varchar, reason varchar, rule_id varchar, correction_id varchar",
    "int_observation": "accession varchar, context_id varchar, cik varchar, report_date date, fair_value double, issuer varchar",
    "wh_fact_observation": "accession_number varchar, src_context_id varchar, cik varchar, report_date date, fair_value double",
    "int_block_check": "accession varchar, cik varchar, report_date date, schedule_seq integer, row_index integer, block_key varchar, "
                       "status varchar",
    "int_page_position": "accession varchar, context_id varchar, table_index integer, row_index integer",
    "stg_filed_document_row": "accession varchar, row_index integer, table_index integer, cells varchar[]",
    "int_position_heading": "accession varchar, context_id varchar, heading_row_index integer, text varchar",
    "int_position_footnote": "accession varchar, context_id varchar, footnote_key varchar",
    "int_footnote_printed": "accession varchar, footnote_key varchar, label integer, text varchar",
    "stg_filed_text_block": "accession varchar, block_index integer, text varchar",
    "stg_filed_fact": "accession varchar, fact_id varchar, concept varchar, context_id varchar, unit_id varchar, value_text varchar, "
                      "value_numeric double, decimals varchar",
    "stg_filed_fact_placement": "accession varchar, fact_id varchar, displayed_text varchar, scale varchar",
    "int_field_read": "accession varchar, context_id varchar, field varchar, value_filed varchar, printed_text varchar, unit varchar, "
                      "decimals varchar",
    "int_position_value_before": "accession varchar, context_id varchar, correction_field varchar, value_before varchar",
    "class_value_rule": "rule_key varchar, basis varchar",
    "int_class_text_rule": "rule_id varchar, unsure_other varchar",
}


def make(path, **rows):
    """A database at path with every table of TABLES; rows[name] is a list of tuples in the column order above."""
    con = duckdb.connect(str(path))
    for name, columns in TABLES.items():
        con.execute(f'create table "{name}" ({columns})')
        if rows.get(name):
            # one insert per 200 rows (executemany takes seconds per hundred rows)
            marks = "(" + ", ".join("?" for _ in columns.split(", ")) + ")"
            data = list(rows[name])
            for start in range(0, len(data), 200):
                chunk = data[start:start + 200]
                con.execute(f'insert into "{name}" values ' + ", ".join(marks for _ in chunk),
                            [v for row in chunk for v in row])
    con.close()
    return path


F_ID = "int_rate_bound_finding:aaaa"


def example_db(path, value="5.0", rows=1, value_before=True, other_fund=False, *, finding=True, findings=(), fields=(),
               spreads=None, blocks=(), other_fund_page=False, finding_rows=()):
    """The one-finding database of the clearing pytests: finding F_ID of fund 0000000001 with `rows` position rows c-1..c-<rows>
    (fair values 1..rows), their printed rows 40.., a footnote, a tag and a read for each. other_fund adds a second fund's row.
    value_before=False leaves int_position_value_before empty (a position whose value cannot be known).

    For the gate pytests (Task 9): finding=False leaves F_ID out of ledger_finding (its rows and attributes stay); findings adds
    more findings of fund 0000000001 (an id, of check 'c', or an (id, check) pair); finding_rows adds ledger_finding_row rows
    (finding_id, check, accession, context_id); spreads maps a context id to its spread text (None: no value), in place of value; fields
    adds int_observation_field rows (tuples in the table's column order); blocks adds int_block_check rows; other_fund_page adds
    the second fund's filing Z with its row z-1 printed on row 40 as S+450, like A's."""
    idx = range(1, rows + 1)
    spreads = spreads or {}

    def spread(i):
        v = spreads.get(f"c-{i}", value)
        return v, (float(v) if v is not None else None)
    data = dict(
        ledger_finding=([(F_ID, "int_rate_bound_finding", "0000000001", None, "s", "seen")] if finding else [])
        + [((f, "c") if isinstance(f, str) else tuple(f)) + ("0000000001", "2026-03-31", "s", "seen") for f in findings],
        ledger_finding_attribute=[(F_ID, "int_rate_bound_finding", "basis_spread", "g", "disposable_citation")],
        ledger_finding_row=[(F_ID, "int_rate_bound_finding", "0000000001", "A", f"c-{i}", "2026-03-31") for i in idx]
        + [(f, chk, "0000000001", acc, ctx, "2026-03-31") for f, chk, acc, ctx in finding_rows],
        int_observation_field=[("A", f"c-{i}", "0000000001", "2026-03-31", "spread", *spread(i), None, "normalised",
                                None, None, None) for i in idx] + list(fields),
        int_block_check=list(blocks),
        int_observation=[("A", f"c-{i}", "0000000001", "2026-03-31", float(i), "Acme Corp") for i in idx],
        int_page_position=[("A", f"c-{i}", 3, 39 + i) for i in idx],
        stg_filed_document_row=[("A", 39 + i, 3, ["Acme Corp", "First lien", "S+450", "1,000"]) for i in idx],
        int_position_footnote=[("A", f"c-{i}", "A|7") for i in idx],
        int_footnote_printed=[("A", "A|7", 7, "Non-accrual")],
        stg_filed_text_block=[("A", 1, "Loans on non-accrual status are listed in note 7.")],
        stg_filed_fact=[("A", f"f{i}", "us-gaap:Spread", f"c-{i}", "pure", "0.045", 0.045, "4") for i in idx],
        stg_filed_fact_placement=[("A", f"f{i}", "S+450", "0") for i in idx],
        int_field_read=[("A", f"c-{i}", "spread", "0.0450", "S+450", "pure", "4") for i in idx],
        int_position_value_before=[("A", f"c-{i}", "basis_spread", value) for i in idx] if value_before else [],
    )
    if other_fund or other_fund_page:
        data["int_observation"].append(("Z", "z-1", "0000000002", "2026-03-31", 99.0, "Other Fund Issuer"))
    if other_fund_page:
        data["int_page_position"].append(("Z", "z-1", 3, 40))
        data["stg_filed_document_row"].append(("Z", 40, 3, ["Other Fund Issuer", "First lien", "S+450", "99"]))
    return make(path, **data)


def example_filed(folder):
    """A filed-layer folder with one filing of fund 0000000001: cik=0000000001/accession=A/document_row.parquet (rows 40..), and
    another fund's filing cik=0000000002/accession=Z/."""
    folder = Path(folder)
    for cik, acc in (("0000000001", "A"), ("0000000002", "Z")):
        d = folder / f"cik={cik}" / f"accession={acc}"
        d.mkdir(parents=True)
        con = duckdb.connect()
        con.execute("create table t as select * from (values (40, 3, ['Acme Corp', 'First lien', 'S+450', '1,000']), "
                    "(41, 3, ['Beta Inc', 'Second lien', 'S+600', '500'])) v(row_index, table_index, cells)")
        con.execute(f"copy t to '{(d / 'document_row.parquet').as_posix()}' (format parquet)")
        con.close()
    return folder
