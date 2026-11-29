-- Text slice L task L1, 2026-11-27: the relabel corrections (kind relabel) by cik: corrections, distinct contexts,
-- distinct accessions, target rows in int_correction_target, and the current outcome. Read-only.
select a.outcome, a.reason
    , count(distinct c.correction_id) as corrs, count(*) as rows_
    , count(distinct a.accession || '|' || a.context_id) as ctxs, count(distinct a.accession) as accs
    , count(*) filter (where trim(coalesce(c.value, '')) = '') as empty_val
    , count(*) filter (where c.value = c.expected_value) as eq_expected
from stg_correction c join int_correction_application a using (correction_id)
where c.kind = 'relabel'
group by 1, 2
