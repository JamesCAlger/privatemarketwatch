-- Slice 6 S6 (2026-12-14): the value-ratio check. Part 1, X06 (principal in dollars over 10 times a positive fair value) per fund: rows
-- before the unfunded-line exemption, rows it excuses, rows flagged; and the flagged rows by ratio band and by fair value band. Part 2:
-- per check group, the three largest rows by fair value with issuer, instrument and the numbers. Read-only.
with o as (
    select o.*, lower(coalesce(o.issuer, '') || ' ' || coalesce(o.instrument_text, '') || ' ' || coalesce(l.label, '')) as text
    from int_observation o left join int_label l using (accession, context_id)
)
, x as (
    select cik, principal_amount_usd / fair_value as ratio, fair_value
         , list_bool_or(list_transform(['revolv', 'delayed draw', 'unfunded', 'undrawn', 'commitment', 'letter of credit', 'credit facility']
             , w -> contains(text, w))) as unfunded
    from o where fair_value > 0 and principal_amount_usd > 10 * fair_value
)
select 'x06' as part, cik, count(*) as rows_before, count(*) filter (where unfunded) as excused, count(*) filter (where not unfunded) as flagged
     , count(*) filter (where not unfunded and ratio >= 1000) as ratio_1000_up
     , count(*) filter (where not unfunded and fair_value < 100000) as fv_under_100k
     , null as group_id, null as report_date, null as fair_value_, null as cost, null as principal_usd, null as issuer, null as instrument_text
from x group by cik
union all
select 'example', cik, null, null, null, null, null, group_id, cast(report_date as varchar), fair_value, cost, principal_amount_usd
     , issuer, instrument_text
from (
    select d.*, o.issuer, o.instrument_text
         , row_number() over (partition by d.group_id order by d.fair_value desc, d.accession, d.context_id) as rn
    from int_value_ratio_detail d join int_observation o using (accession, context_id)
)
where rn <= 3
order by 1 desc, 2, 8
