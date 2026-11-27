-- Text slice L task L0 fix round 1, ruling 6: the positions with an "incl/includes ... PIK" cell that the "included" rule
-- mechanism does not treat as a margin: the cell sits on the all-in rate (shape starts with a bare number), or on a
-- margin whose number no margin role reads. One row per position with the accession, context and printed text. Change
-- nothing on these. Read-only; use run_sql.py with a row limit.
select cik, accession, context_id, shape, cell_text, column_holds, pik_margin
from int_text_rate_read_cell
where regexp_matches(lower(cell_text), 'incl') and status = 'read' and field in ('pik_rate', 'all_in_rate')
  and pik_margin is null
order by 1, 4, 2, 3
