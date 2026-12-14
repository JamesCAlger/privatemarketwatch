-- Slice 6 S4p (MEASUREMENT ONLY): what the owner's "page over tag, unless read from the instrument name" ruling would change. Same rows
-- as q_s4p_detail.sql (its CTEs are repeated here; keep the two in step). A position and field can appear in both bases; this file
-- counts distinct position-and-published-field pairs, the accepted basis first. Per pair:
--   source         where the page number is read from (schedule_rate_column or instrument_name_column; see q_s4p_detail.sql)
--   published_now  page: the published value already equals the page number (within 0.005; a correction set it); tag: it equals the
--                  tag (the ruling would change it to the page number); unresolved: no value is published; other
--   size           abs(page - tag): under 0.5, 0.5 to 5, 5 and over (percentage points)
-- Output: per basis, fund, published field, source, published_now: pairs, and the size of what would change (pairs whose published
-- value is not the page number: mean and max abs difference between the published value and the page number). Read-only.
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
, j as (
    select d.*, u.header_signature, u.table_signature
         , case when list_contains(n.instrument_columns, u.header_signature) or list_contains(n.issuer_columns, u.header_signature)
                then 'instrument_name_column' when u.unit_key is null then 'unknown' else 'schedule_rate_column' end as source
         , case d.field when 'spread_cash' then 'spread' when 'spread' then 'spread' when 'pik_spread' then 'pik_rate'
                        when 'pik_rate' then 'pik_rate' when 'cash_rate' then 'interest_rate_cash' else 'interest_rate' end as published_field
    from d
    left join unit u using (unit_key)
    left join name_rule n on n.cik = d.cik and n.table_signature = u.table_signature
)
, pair as (
    select j.*, o.value_num as published_value
         , row_number() over (partition by j.accession, j.context_id, j.published_field order by j.basis) as k
    from j
    left join obs o on o.accession = j.accession and o.context_id = j.context_id and o.field = j.published_field
)
, c as (
    select *
         , case when published_value is null then 'unresolved'
                when abs(published_value - page_min) <= 0.005 then 'page'
                when abs(published_value - tag) <= 0.005 then 'tag'
                else 'other' end as published_now
    from pair where k = 1
)
select basis, cik, published_field, source, published_now, count(*) as pairs
     , round(avg(abs(published_value - page_min)) filter (where published_now <> 'page'), 4) as mean_change
     , round(max(abs(published_value - page_min)) filter (where published_now <> 'page'), 4) as max_change
     , count(*) filter (where abs(page_min - tag) < 0.5) as diff_lt_05
     , count(*) filter (where abs(page_min - tag) >= 0.5 and abs(page_min - tag) < 5) as diff_05_5
     , count(*) filter (where abs(page_min - tag) >= 5) as diff_ge_5
from c
group by all
order by 1, 2, 3, 4, 5
