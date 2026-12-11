-- Slice I task I0 (d): totals of q_i0_20's two text lists per fund and rule: listed texts, published positions whose
-- industry-level heading (cleaned, case-folded as q_i0_11) is in the list, the fund's published positions, and production
-- rows (not underlying_schedule) whose extracted_industry is in the list. A position counts once.
with w as (
    select regexp_extract(filename, '(\d{10})\.json$', 1) as cik, json as j
    from read_json_objects('wrappers/000*.json', format = 'auto', filename = true)
)
, lists as (
    select cik, 'printed_industry_labels' as rule, unnest(from_json(j->'$.source_encodings.printed_industry_labels', '["VARCHAR"]')) as text from w
    union all
    select cik, 'extra_industry_labels', unnest(from_json(j->'$.staging.extra_industry_labels', '["VARCHAR"]')) from w
)
, lk as (select distinct cik, rule, lower(trim(text)) as t from lists)
, pos as (select r.accession, r.context_id, r.cik from int_row_corrected r where r.is_published)
, h as (
    select p.cik, p.accession, p.context_id,
        lower(trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g'))) as t
    from int_position_heading h join pos p using (accession, context_id)
    where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
)
, prod as (
    select cik, lower(trim(extracted_industry)) as ind from stg_holdings where accounting_record_class is distinct from 'underlying_schedule'
)
select l.cik, l.rule, count(*) as texts,
    (select count(*) from h where h.cik = l.cik and h.t in (select t from lk k where k.cik = l.cik and k.rule = l.rule)) as published_positions,
    (select count(*) from pos where pos.cik = l.cik) as fund_published,
    (select count(*) from prod where prod.cik = l.cik and prod.ind in (select t from lk k where k.cik = l.cik and k.rule = l.rule)) as production_rows
from lk l group by 1, 2 order by 1, 2
