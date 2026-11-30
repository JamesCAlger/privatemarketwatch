-- C12: which class cases the CI fixture reaches (run on a fixture database ci.duckdb). One row per position and field with its
-- status, source, held and the label check, plus the issuer kind and the read_by of the position model.
select r.cik, r.context_id, r.field, r.value, r.status, r.source, r.label_value, r.label_check, r.held_summary, r.superseded, r.conflicts,
       p.read_by, p.issuer_kind, p.issuer_kind_from, p.rollup_status
from int_text_class_read r
left join int_class_position p on p.accession = r.accession and p.context_id = r.context_id
where r.status <> 'no_value' or r.held_summary is not null or r.label_value is not null
order by r.cik, r.context_id, r.field
