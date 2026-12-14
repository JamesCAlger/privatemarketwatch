-- Slice 6 S4p: the column units where the proposed printed-rate read (int_text_check_number_tag) and the tag differ: per fund, unit,
-- field and published flag, the unit's header texts (int_text_column_unit), and the instrument and issuer columns the fund's page name
-- rules name for that table (int_page_name_rule). Read-only.
with d as (select * from int_text_check_number_tag where verdict = 'differs')
, u as (select unit_key, header_text, group_header_text, table_signature, header_signature, cik from int_text_column_unit)
, nr as (select cik, table_signature, string_agg(distinct instrument_column, ';') as instrument_column
              , string_agg(distinct issuer_column, ';') as issuer_column from int_page_name_rule group by all)
select d.cik, d.is_published, d.field, d.unit_key, u.header_text, u.group_header_text, u.header_signature, nr.instrument_column
     , nr.issuer_column, count(*) as n, any_value(d.cell_text) as example
from d left join u using (unit_key) left join nr on nr.cik = d.cik and nr.table_signature = u.table_signature
group by all order by all
