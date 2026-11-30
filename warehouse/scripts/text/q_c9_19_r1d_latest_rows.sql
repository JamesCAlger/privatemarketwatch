-- C9 fix round 1 (review I2): the R1d candidates of each fund's latest quarter, one line each (written to docs/c9_r1d_latest_rows.csv by
-- scripts/text/l8_export_list.py): fund, quarter, issuer, printed instrument text, the printed text that gave the class, the category the cell
-- states (if any), the nearest heading path, principal, cost, principal / cost, shares, fair value (all corrected), class_basis, key.
with k as (select * from int_class_value_candidate where rule like 'R1d%' and field = 'principal_amount'),
latest as (select cik, max(report_date) as latest from int_row_corrected where is_published group by cik),
v as (select accession, context_id, any_value(value) filter (where field = 'cost') as cost, any_value(value) filter (where field = 'shares') as shares
        , any_value(value) filter (where field = 'fair_value') as fair_value
      from int_field_corrected where field in ('cost', 'shares', 'fair_value') group by all),
cell as (select accession, context_id, any_value(value) as cell_category from int_text_class_source
         where source = 'cell' and field = 'category' and value is not null group by all),
hp as (select accession, context_id, string_agg(text, ' > ' order by heading_level) as heading_path from int_position_heading group by all)
select d.fund_name as fund, k.cik, k.report_date as quarter, iss.value as issuer, it.value as instrument_text
    , coalesce(rt.source || ': ' || rt.text_printed, cp.category_source) as printed_class_text, k.category, cell.cell_category
    , hp.heading_path, k.value_before as principal, v.cost, round(k.value_before / nullif(v.cost, 0), 3) as principal_over_cost
    , v.shares, v.fair_value, k.class_basis, k.rule as sub_rule, k.accession || '|' || k.context_id as key
from k
join latest l on l.cik = k.cik and l.latest = k.report_date
left join v on v.accession = k.accession and v.context_id = k.context_id
left join int_class_position cp on cp.accession = k.accession and cp.context_id = k.context_id
left join int_class_text_rule rt on rt.rule_id = k.category_rule_id
left join cell on cell.accession = k.accession and cell.context_id = k.context_id
left join hp on hp.accession = k.accession and hp.context_id = k.context_id
left join int_name_corrected iss on iss.accession = k.accession and iss.context_id = k.context_id and iss.field = 'issuer'
left join int_name_corrected it on it.accession = k.accession and it.context_id = k.context_id and it.field = 'instrument_text'
left join dim_fund d on d.cik = k.cik
order by k.cik, v.fair_value desc nulls last
