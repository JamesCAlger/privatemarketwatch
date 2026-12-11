"""Class reread picks up applied corrections to the instrument text."""
from pathlib import Path

import duckdb
from jinja2 import Environment


def test_class_reread_uses_corrected_instrument_on_newly_placed_page():
    model = Path(__file__).resolve().parents[1] / "models/intermediate/class/int_class_corrected_page.sql"
    env = Environment()
    # Expose the input to the class interpreter, which has separate rule tests.
    env.globals.update(ref=lambda name: name,
                       class_text_read=lambda pos, cell, heading, label: f"(select * from {cell})")
    sql = env.from_string(model.read_text(encoding="utf-8")).render()
    with duckdb.connect() as con:
        con.execute("""
            create table int_name_corrected as
            select 'A' as accession, ctx as context_id, 'instrument_text' as field, true as is_published,
                v as value, vb as value_before, vr as value_read, id as correction_id
            from (values
                ('replacement', 'Label Loan', 'Printed Loan', 'Label Loan', '1'),
                ('withdrawal', null, 'Printed Loan', null, '2'),
                ('unmodified', 'Printed Loan', 'Printed Loan', null, null)
            ) t(ctx, v, vb, vr, id);

            create table int_name_corrected_page_cell as
            select accession, context_id, 'Printed Loan' as instrument_text from int_name_corrected;

            create table int_row_corrected as
            select accession, context_id, '1' as cik, date '2026-03-31' as report_date, is_published, false as is_cash
            from int_name_corrected;

            create table int_position_heading (accession varchar, context_id varchar, heading_rank integer,
                distance_rows integer, text varchar);
            create table int_label_part (accession varchar, context_id varchar, part varchar, text varchar);
        """)
        rows = con.execute(f"select context_id, text from ({sql}) order by context_id").fetchall()

    assert rows == [
        ("replacement", "Label Loan"),
        ("unmodified", "Printed Loan"),
        ("withdrawal", None),
    ]
