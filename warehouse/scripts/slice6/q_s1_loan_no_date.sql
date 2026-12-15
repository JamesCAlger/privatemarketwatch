-- Slice 6 S1: published loan positions (int_class_corrected asset_category = 'LOAN') placed on one row whose maturity
-- cell is not a date (N/A) or missing, outside Blue Owl's unfunded-commitment table (no maturity column there). With the
-- label, the table signature, the fair value, production's maturity and source.
with pos as (
    select accession, context_id, cik, report_date, row_index, table_index
    from main.int_page_position where placement_status = 'one_row' and is_published
), cat as (
    select accession, context_id, any_value(value) filter (where field = 'asset_category') as asset_category
    from main.int_class_corrected group by all
), cell as (
    select p.*, t.text, s.table_signature
         , exists (select 1 from main.int_page_column c where c.accession = p.accession and c.table_index = p.table_index
                   and c.header_signature = 'maturitydate') as table_has_column
    from pos p
    left join main.int_text_cell t on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
                                  and t.header_signature = 'maturitydate'
    left join main.int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
)
select x.cik, x.report_date, x.context_id, coalesce(x.text, '(no cell)') as cell, x.table_has_column
     , left(cf.identifier_label, 60) as label, fv.value as fair_value, h.maturity_date as prod_maturity, h.maturity_date_source as prod_source
     , left(x.table_signature, 50) as table_signature
from cell x
join cat on cat.accession = x.accession and cat.context_id = x.context_id
left join main.int_context_feature cf on cf.accession = x.accession and cf.context_id = x.context_id
left join main.int_field_corrected fv on fv.accession = x.accession and fv.context_id = x.context_id and fv.field = 'fair_value'
left join main.stg_holdings h on h.accession_number = x.accession and h.src_context_id = x.context_id
where cat.asset_category = 'LOAN'
  and not coalesce(regexp_full_match(trim(x.text), '\d{1,2}(/\d{1,2})?/\d{4}'), false)
  and (x.cik <> '0001812554' or x.table_has_column)
order by 1, 2
