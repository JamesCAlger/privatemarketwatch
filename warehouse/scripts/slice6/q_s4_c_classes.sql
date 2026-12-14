-- Slice 6 S4 design, part C: published positions whose all-in rate is absent, by asset_category (int_observation),
-- by sign of fair value and cost, and by whether a footnote reads the position as unfunded
-- (int_position_status status_code unfunded; read, not published). Read-only.
with o as (
    select o.accession, o.context_id, o.cik, o.asset_category, o.fair_value, o.cost, o.principal_amount
    from main.int_observation o
    join main.int_observation_field f
        on f.accession = o.accession and f.context_id = o.context_id and f.field = 'interest_rate'
    where f.status_class = 'absent'
), unf as (
    select distinct accession, context_id from main.int_position_status where status_code = 'unfunded'
)
select asset_category
     , case when fair_value > 0 and coalesce(cost, 0) >= 0 then 'fv>0, cost>=0'
            when fair_value > 0 then 'fv>0, cost<0'
            when fair_value = 0 then 'fv=0'
            else 'fv<0 or null' end as sign
     , u.accession is not null as unfunded_footnote
     , count(*) as positions
from o left join unf u using (accession, context_id)
group by all
order by 1, 2, 3
