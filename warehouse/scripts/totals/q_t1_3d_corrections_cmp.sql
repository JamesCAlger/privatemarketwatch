-- Task T1, measurement 3d: what else reads the contexts q_t1_3_moved.sql would move. (a) corrections targeting them
-- (int_correction_target), with kind, field, screen outcome, application outcome and the row reason int_row_corrected
-- gives the context; (b) cmp_row_set rows on them, per side and cause; (c) published rows on them (must be 0).
-- Seed read from disk (run from warehouse/). Read-only.
with seed as (
    select axis, kind from read_csv('seeds/aggregate_axis.csv', header = true, all_varchar = true)
)
, ctx as (
    select s.accession, s.context_id, s.cik
    from int_role_structure s
    join int_context_feature cf on cf.accession = s.accession and cf.context_id = s.context_id
    where s.role = 'not_schedule' and s.role_rule = 1
      and cf.is_filing_period_end and cf.fair_value_source = 'standard'
)
, per_ctx as (
    select c.accession, c.context_id, bool_and(sd.kind is not null) as all_listed
    from ctx c
    join stg_filed_context_member m on m.accession = c.accession and m.context_id = c.context_id
    left join seed sd on sd.axis = regexp_replace(m.axis, '^.*:', '') and sd.kind in ('class', 'industry', 'affiliation', 'issuer')
    group by 1, 2
)
, moved as (
    select c.* from ctx c left join per_ctx p on p.accession = c.accession and p.context_id = c.context_id
    where (p.context_id is null and exists (select 1 from seed where kind = 'none')) or p.all_listed
)
select 'a_correction' as part, t.cik, t.kind || ' ' || t.field || ' ' || t.key_resolution as what
    , coalesce(sc.screen_outcome, 'passes') || ' / ' || coalesce(rc.row_reason, 'not a position') as outcome
    , count(*) as n, min(t.correction_id) as sample
from int_correction_target t
semi join moved m on m.accession = t.accession and m.context_id = t.context_id
left join int_correction_screen sc on sc.correction_id = t.correction_id and sc.accession = t.accession and sc.context_id = t.context_id
left join int_row_corrected rc on rc.accession = t.accession and rc.context_id = t.context_id
group by all
union all
select 'b_cmp_row_set', c.cik, c.basis || ' ' || c.side || ' ' || coalesce(c.role, '-') || '/' || coalesce(cast(c.role_rule as varchar), '-'), c.cause || '|' || coalesce(c.cause_detail, ''), count(*), min(c.context_id)
from cmp_row_set c
semi join moved m on m.accession = c.accession and m.context_id = c.context_id
group by all
union all
select 'c_published', r.cik, r.row_reason, cast(r.is_published as varchar), count(*), min(r.context_id)
from int_row_corrected r
semi join moved m on m.accession = r.accession and m.context_id = r.context_id
group by all
order by 1, 2, 3
