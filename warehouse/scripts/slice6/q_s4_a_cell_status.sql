-- Slice 6 S4 design, part A: for the spread_with_pik positions whose printed total is not read today
-- (int_text_rate_read.spread_status not in sum_of_legs, cash_leg_only), what int_text_rate_read_cell did with each
-- number of the printed rate cell: field, status, number index, per fund and cell shape. Read-only.
with u as (
    select accession, context_id, cik
    from main.int_observation_field
    where field = 'spread' and status_class = 'unresolved'
), f as (
    select accession, context_id
         , any_value(value_filed) filter (where field = 'spread') as s_filed
         , any_value(value_filed) filter (where field = 'pik_rate') as p_filed
    from main.int_field_corrected where field in ('spread', 'pik_rate') group by all
), pop as (
    select u.* from u join f using (accession, context_id) where f.s_filed > 0 and f.p_filed > 0
), t as (
    select accession, context_id, spread_status from main.int_text_rate_read
)
select p.cik, c.shape, c.number_index, coalesce(c.field, '-') as field, c.status, count(*) as cells
from pop p
left join t using (accession, context_id)
join main.int_text_rate_read_cell c using (accession, context_id)
where coalesce(t.spread_status, 'none') not in ('sum_of_legs', 'cash_leg_only')
group by all
order by 1, 2, 3, 4
