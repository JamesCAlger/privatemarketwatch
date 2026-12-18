"""Small build databases for the clearing pytests. Each table has only the columns scripts/clearing/facts.py reads; the CI
fixture build checks those columns against the real models (facts.check_schema).

Column types follow the full build of 2026-12-18 where facts.py depends on them: stg_filed_document_row.cells is varchar[],
stg_filed_fact.decimals varchar, int_page_position.row_index integer, int_footnote_printed.label integer and
stg_filed_fact_placement.scale varchar (the real models; the plan had label varchar and scale integer)."""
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
            marks = ", ".join("?" for _ in columns.split(", "))
            con.executemany(f'insert into "{name}" values ({marks})', rows[name])
    con.close()
    return path
