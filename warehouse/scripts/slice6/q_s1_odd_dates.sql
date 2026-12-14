-- Slice 6 S1: the published page maturity cells outside 1950..2098 or before the report date (q_s1_formats.sql parse),
-- with the position's identifier label, the tagged maturity held today and the asset category.
with pos as (
    select accession, context_id, cik, report_date, row_index, table_index
    from main.int_page_position where placement_status = 'one_row' and is_published
), parsed as (
    select p.*, t.text
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(t.text), '%m/%d/%Y')::date
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(t.text), '%d/%m/%Y')::date) end as d
    from pos p
    join main.int_text_cell t
      on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
     and t.header_signature = 'maturitydate'
)
select x.cik, x.report_date, x.accession, x.context_id, x.text, x.d
     , case when year(x.d) < 1950 or year(x.d) >= 2099 then 'out_of_range' else 'before_report_date' end as kind
     , f.value_date as held_date
     , left(cf.identifier_label, 70) as label
from parsed x
left join main.int_field_corrected f on f.accession = x.accession and f.context_id = x.context_id and f.field = 'maturity_date'
left join main.int_context_feature cf on cf.accession = x.accession and cf.context_id = x.context_id
where x.d is not null and (year(x.d) < 1950 or year(x.d) >= 2099 or x.d < x.report_date)
order by kind desc, x.cik, x.report_date
