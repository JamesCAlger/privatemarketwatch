-- Totals slice T3 (controller ruling R12): no printed total row that is a finding (status context_unresolved or
-- context_not_aggregate) sits on a context that is published, before or after corrections. Measured 2026-11-30: 0
-- (scripts/totals/q_t3_6_counts.sql; 205 rows since fix round 1, was 165). A published one would be a total counted as a position. Error.
select t.accession, t.row_index, t.context_id, t.status
from {{ ref('int_page_total_row') }} t
where t.status in ('context_unresolved', 'context_not_aggregate')
  and (exists (select 1 from {{ ref('int_source_row') }} s
               where s.accession = t.accession and s.context_id = t.context_id and s.is_published)
    or exists (select 1 from {{ ref('int_row_corrected') }} r
               where r.accession = t.accession and r.context_id = t.context_id and r.is_published))
