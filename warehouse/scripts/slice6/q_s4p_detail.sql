-- Slice 6 S4p (owner ruling 2026-12-14, MEASUREMENT ONLY: "the page takes precedence over the tag if the page value is not read from
-- the instrument name text"). Every published position and field where a printed-rate read and the tag disagree, from two bases:
--   accepted  int_text_rate_read (the accepted rules) status differs_from_tag or printed_wins_over_tag, per read field
--             (spread_cash against the spread tag, pik_spread and pik_rate against the PIK tag, all_in_rate against the all-in
--             interest_rate tag). The page number is the read cell value (int_text_rate_read_cell, status read) of that field.
--   proposed  int_text_check_number_tag verdict differs (the proposed rules of text slice R phase 2, not a reading of record).
-- For each: fund, date, field, the tag, the page number, the cell text, the column header of the cell (int_text_column_unit),
-- WHERE the page number is read from (source), the value published today (int_observation_field, field mapped: spread_cash ->
-- spread, pik_spread and pik_rate -> pik_rate, all_in_rate and fixed_rate -> interest_rate, cash_rate -> interest_rate_cash),
-- and the instrument label's rate text where the label carries one (int_label_part part rate_text; informational: no reader reads
-- a rate from it).
-- source: instrument_name_column where the cell's column is the column the fund's page name rule takes the instrument or issuer
-- from (int_page_name_rule instrument_column or issuer_column, same table_signature); else schedule_rate_column. Both reads take
-- numbers only from int_text_cell cells of schedule columns (a rate_column rule or a proposed rate column); neither reads the XBRL
-- label, so no row can have source label. Read-only.
with pub as (select accession, context_id from int_row_corrected where is_published)
, unit as (select unit_key, header_text, table_signature, header_signature from int_text_column_unit)
, name_rule as (
    select cik, table_signature, list(distinct instrument_column) as instrument_columns, list(distinct issuer_column) as issuer_columns
    from int_page_name_rule group by all
)
, acc as (
    select r.accession, r.context_id, r.cik, r.report_date, x.field, x.status, x.tag
    from int_text_rate_read r
    semi join pub p on p.accession = r.accession and p.context_id = r.context_id
    cross join lateral (values
        ('spread_cash', r.spread_cash_status, r.spread_tag),
        ('pik_spread', r.pik_spread_status, r.pik_rate_tag),
        ('all_in_rate', r.all_in_rate_status, r.all_in_rate_tag),
        ('pik_rate', r.pik_rate_status, r.pik_rate_tag)) x(field, status, tag)
    where x.status in ('differs_from_tag', 'printed_wins_over_tag')
)
, acc_cell as (
    select a.accession, a.context_id, a.field
         , min(c.value) as page_min, max(c.value) as page_max
         , string_agg(distinct c.cell_text, ' || ') as cell_text
         , min(c.unit_key) as unit_key
    from acc a
    join int_text_rate_read_cell c on c.accession = a.accession and c.context_id = a.context_id and c.status = 'read'
        and (c.field = a.field
             or (a.field = 'all_in_rate' and (c.field = 'fixed_rate' or (c.field = 'pik_rate' and c.whole_coupon)))
             or (a.field = 'pik_spread' and c.field = 'pik_rate' and c.pik_margin is not null))
    group by all
)
, accepted as (
    select 'accepted' as basis, a.accession, a.context_id, a.cik, a.report_date, a.field, a.status, a.tag, c.page_min, c.page_max
         , c.cell_text, c.unit_key
    from acc a left join acc_cell c using (accession, context_id, field)
)
, proposed as (
    select 'proposed', t.accession, t.context_id, t.cik, t.report_date, t.field, t.verdict, t.tag_value, t.value, t.value, t.cell_text
         , t.unit_key
    from int_text_check_number_tag t
    semi join pub p on p.accession = t.accession and p.context_id = t.context_id
    where t.verdict = 'differs'
)
, d as (select * from accepted union all select * from proposed)
, obs as (
    select accession, context_id, field, value_num, status, reason
    from int_observation_field
    where field in ('spread', 'pik_rate', 'interest_rate', 'interest_rate_cash')
)
, lbl as (
    select accession, context_id, string_agg(text, ' ; ') as label_rate_text from int_label_part where part = 'rate_text' group by all
)
select d.basis, d.cik, d.report_date, d.field, d.status as page_tag_status, round(d.tag, 4) as tag_value
     , round(d.page_min, 4) as page_value, case when d.page_max - d.page_min > 0.005 then round(d.page_max, 4) end as page_value_2
     , round(d.page_min - d.tag, 4) as difference
     , o.field as published_field, round(o.value_num, 4) as published_value, o.status as published_status
     , d.cell_text, u.header_text
     , case when list_contains(n.instrument_columns, u.header_signature) or list_contains(n.issuer_columns, u.header_signature)
            then 'instrument_name_column' when u.unit_key is null then 'unknown' else 'schedule_rate_column' end as source
     , l.label_rate_text
     , d.accession, d.context_id
from d
left join unit u using (unit_key)
left join name_rule n on n.cik = d.cik and n.table_signature = u.table_signature
left join obs o on o.accession = d.accession and o.context_id = d.context_id
    and o.field = case d.field when 'spread_cash' then 'spread' when 'spread' then 'spread' when 'pik_spread' then 'pik_rate'
                               when 'pik_rate' then 'pik_rate' when 'cash_rate' then 'interest_rate_cash' else 'interest_rate' end
left join lbl l on l.accession = d.accession and l.context_id = d.context_id
order by d.basis, d.cik, d.field, d.report_date
