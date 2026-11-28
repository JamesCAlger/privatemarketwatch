-- L9 fix round: the basis of cmp_name per fund. Positions published in the warehouse, those in the comparison (published, on both sides,
-- quarter not excluded), and the difference by reason.
with wh as (
    select cik, accession, context_id, report_date from int_row_corrected where role = 'position' and is_published
), cls as (
    select w.cik, w.accession, w.context_id,
      case
        when not exists (select 1 from stg_holdings h where h.cik = w.cik and h.report_date = w.report_date) then 'excluded_quarter'
        when exists (select 1 from cmp_row_set c where c.basis = 'published' and c.side = 'both' and c.accession = w.accession and c.context_id = w.context_id) then 'in_comparison'
        when exists (select 1 from cmp_row_set c where c.basis = 'published' and c.side = 'new_only' and c.accession = w.accession and c.context_id = w.context_id) then 'published_one_side_only'
        else 'other'
      end as reason
    from wh w
)
select cik, count(*) as published_in_warehouse,
  count(*) filter (where reason = 'in_comparison') as in_comparison,
  count(*) filter (where reason = 'published_one_side_only') as published_one_side_only,
  count(*) filter (where reason = 'excluded_quarter') as excluded_quarter,
  count(*) filter (where reason = 'other') as other
from cls group by 1 order by 1;
