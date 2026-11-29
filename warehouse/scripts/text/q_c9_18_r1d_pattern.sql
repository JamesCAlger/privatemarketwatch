-- C9 fix round 1 (review I2): R1d candidates (all R1d keys; principal rows), per fund, all quarters and the fund's latest quarter: principal
-- within 1.5 pct of the corrected cost; a share count on the row; class from a heading alone (category_source heading, and the cell states no
-- category in int_text_class_source); no instrument text printed (int_name_corrected).
with k as (select accession, context_id, cik, report_date, value_before as principal from int_class_value_candidate
           where rule like 'R1d%' and field = 'principal_amount'),
latest as (select cik, max(report_date) as latest from int_row_corrected where is_published group by cik),
v as (select accession, context_id, any_value(value) filter (where field = 'cost') as cost, any_value(value) filter (where field = 'shares') as shares
      from int_field_corrected where field in ('cost', 'shares') group by all),
cp as (select accession, context_id, category_source from int_class_position),
cell as (select distinct accession, context_id from int_text_class_source where source = 'cell' and field = 'category' and value is not null),
it as (select accession, context_id, value as instrument from int_name_corrected where field = 'instrument_text'),
x as (
  select k.*, k.report_date = l.latest as is_latest, v.cost, v.shares
    , v.cost is not null and abs(k.principal - v.cost) <= 0.015 * abs(v.cost) as near_cost
    , cp.category_source = 'heading' and cell.accession is null as heading_alone
    , it.instrument is null as no_instrument_text
  from k join latest l using (cik) left join v using (accession, context_id) left join cp using (accession, context_id)
  left join cell using (accession, context_id) left join it using (accession, context_id)
)
select coalesce(d.fund_name, 'all funds') as fund, x.cik
  , case when grouping(is_latest) = 1 then 'all quarters' when is_latest then 'latest' else 'earlier' end as quarters, count(*) as positions
  , count(*) filter (where near_cost) as principal_within_1_5pct_cost
  , count(*) filter (where shares is not null) as with_share_count
  , count(*) filter (where heading_alone) as class_from_heading_alone
  , count(*) filter (where no_instrument_text) as no_instrument_text
  , count(*) filter (where near_cost and heading_alone and shares is null) as all_three
from x left join dim_fund d using (cik)
group by grouping sets ((d.fund_name, x.cik, is_latest), (d.fund_name, x.cik), (is_latest), ())
order by 2 nulls last, 3
