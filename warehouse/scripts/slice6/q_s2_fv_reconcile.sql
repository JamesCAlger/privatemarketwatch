-- Slice 6 S3: per fund, the sum of fair_value in wh_fact_observation against the sum of the final fair value in int_field_classed over
-- the published positions (int_row_corrected is_published). Both read the same chain, so equality shows the union and the pivot lose or
-- add nothing; it does not show a fair value is right. Read-only.
with mart as (
    select cik, count(*) as positions, count(fair_value) as with_fair_value, sum(fair_value) as fair_value_mart
    from wh_fact_observation group by 1
)
, classed as (
    select c.cik, count(c.value) as with_fair_value, sum(c.value) as fair_value_classed
    from int_field_classed c
    semi join (select accession, context_id from int_row_corrected where is_published) p
        on p.accession = c.accession and p.context_id = c.context_id
    where c.field = 'fair_value'
    group by 1
)
select coalesce(m.cik, c.cik) as cik, m.positions, m.with_fair_value as with_fv_mart, c.with_fair_value as with_fv_classed,
    round(m.fair_value_mart, 2) as fair_value_mart, round(c.fair_value_classed, 2) as fair_value_classed,
    m.fair_value_mart - c.fair_value_classed as difference
from mart m full outer join classed c using (cik)
order by 1
