-- Slice 6 S7 (2026-12-15): baseline_int_label_unparsed re-measured on the final value. Its rows (published after corrections, label
-- outcome unparsed) by where the published issuer and instrument text come from in int_observation_field (rule id prefix and grade),
-- and whether the row is in int_text_name_held (the rows of int_text_name_finding). Read-only.
with lun as (
    select o.accession, o.context_id, o.cik from main.int_label_outcome o
    join main.int_row_corrected r on r.accession = o.accession and r.context_id = o.context_id and r.is_published
    where o.outcome = 'unparsed'
)
select l.cik, f.field, f.status, f.grade
    , exists (select 1 from main.int_text_name_held n where n.accession = l.accession and n.context_id = l.context_id) as in_name_finding
    , count(*) as rows
from lun l
join main.int_observation_field f on f.accession = l.accession and f.context_id = l.context_id and f.field in ('issuer', 'instrument_text')
group by all
order by 1, 2, 3, 4, 5
