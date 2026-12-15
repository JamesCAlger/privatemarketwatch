-- Slice 6 (2026-12-15): the R2b no-all-in reading rule (int_rate_margin_reading_absent). Error, ceiling 0. Fails on:
--   two rows for one position;
--   a row whose position also has a decided row of int_rate_page_over_tag (the two would set one field twice in int_field_classed);
--   a row whose published spread is not the signed R2b's (int_field_classed spread rule R2b, applied, a value);
--   a row whose published interest_rate, interest_rate_cash or interest_rate_kind (int_observation_field) is not absent with reason
--   margin_reading_no_all_in and no value.
with m as (select * from {{ ref('int_rate_margin_reading_absent') }})

select accession, context_id, 'two rows for one position' as problem
from m
group by accession, context_id
having count(*) > 1
union all
select m.accession, m.context_id, 'also decided by the page-over-tag rule'
from m
semi join {{ ref('int_rate_page_over_tag') }} p
    on p.accession = m.accession and p.context_id = m.context_id and p.decision = 'page'
union all
select m.accession, m.context_id, 'spread not set by the signed R2b'
from m
anti join (
    select accession, context_id from {{ ref('int_field_classed') }}
    where field = 'spread' and rule = 'R2b' and rule_kind = 'class_rule' and applied and value is not null
) c on c.accession = m.accession and c.context_id = m.context_id
union all
select m.accession, m.context_id, 'rate field not absent with this reason: ' || o.field
from m
join {{ ref('int_observation_field') }} o on o.accession = m.accession and o.context_id = m.context_id
where o.field in ('interest_rate', 'interest_rate_cash', 'interest_rate_kind')
  and (o.status is distinct from 'absent' or o.status_class is distinct from 'absent' or o.value is not null
       or o.reason is distinct from 'margin_reading_no_all_in')
