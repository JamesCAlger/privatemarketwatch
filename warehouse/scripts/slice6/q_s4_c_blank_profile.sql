-- Slice 6 S4 design, part C: profile of the drawn loans with no all-in rate, no spread and a blank row in every ruled
-- rate column (group C3a): non-accrual status, a PIK rate, a maturity, instrument text, fair value against cost.
-- Per fund. Read-only.
with o as (
    select o.*
    from main.int_observation o
    join main.int_observation_field f
        on f.accession = o.accession and f.context_id = o.context_id and f.field = 'interest_rate'
    join main.int_observation_field s
        on s.accession = o.accession and s.context_id = o.context_id and s.field = 'spread'
    where f.status_class = 'absent' and s.status_class = 'absent'
      and o.asset_category = 'LOAN' and o.fair_value > 0 and coalesce(o.cost, 0) >= 0
), rc as (
    select distinct cik, table_signature, header_signature from main.int_text_rate_rule where action = 'rate_column'
), pp as (
    select accession, context_id, row_index from main.int_page_position where placement_status = 'one_row'
), txt as (
    select distinct c.accession, c.row_index
    from main.int_text_cell c
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
)
select o.cik, o.nonaccrual_status, o.pik_rate is not null as has_pik, o.maturity_date is not null as has_maturity
     , o.fair_value < 0.5 * o.cost as fv_below_half_cost
     , count(*) as positions
     , arg_max(o.issuer || ' | ' || coalesce(o.instrument_text, ''), o.report_date) as example
from o
join pp using (accession, context_id)
left join txt t on t.accession = pp.accession and t.row_index = pp.row_index
where t.accession is null
group by all
order by 1, positions desc
