-- Slice I task I0 (d): existing industry rules in the wrapper copies (warehouse/wrappers/<cik>.json, read only; spec
-- 19-T7): source_encodings.printed_industry_labels, staging.extra_industry_labels (one row per listed text),
-- source_encodings.gics_industry_carry_back (one row), dispatch.industry_from_identifier_re (one row). Coverage per row:
-- published positions whose heading at the fund's industry level (Apollo 1, the others 0; cleaned and case-folded as
-- q_i0_11) equals the text, and production rows (stg_holdings, not underlying_schedule) whose extracted_industry equals it.
-- For carry_back: published positions and production rows of the fund dated on or before the date. For
-- industry_from_identifier_re: production rows whose bdc_investment_identifier matches the pattern, and of those whose
-- extracted_industry equals the captured text.
with w as (
    select regexp_extract(filename, '(\d{10})\.json$', 1) as cik, json as j
    from read_json_objects('wrappers/000*.json', format = 'auto', filename = true)
)
, lists as (
    select cik, 'printed_industry_labels' as rule, unnest(from_json(j->'$.source_encodings.printed_industry_labels', '["VARCHAR"]')) as text from w
    union all
    select cik, 'extra_industry_labels', unnest(from_json(j->'$.staging.extra_industry_labels', '["VARCHAR"]')) from w
)
, carry as (
    select cik, 'gics_industry_carry_back' as rule, unnest(from_json(j->'$.source_encodings.gics_industry_carry_back', '["VARCHAR"]')) as text from w
)
, ifr as (
    select cik, 'industry_from_identifier_re' as rule, j->>'$.dispatch.industry_from_identifier_re' as pattern from w
    where j->>'$.dispatch.industry_from_identifier_re' is not null
)
, pos as (select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published)
, h as (
    select p.cik, p.report_date,
        lower(trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g'))) as t
    from int_position_heading h join pos p using (accession, context_id)
    where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
)
, prod as (
    select cik, report_date, lower(trim(extracted_industry)) as ind, extracted_industry, bdc_investment_identifier
    from stg_holdings where accounting_record_class is distinct from 'underlying_schedule'
)
select l.cik, l.rule, l.text,
    (select count(*) from h where h.cik = l.cik and h.t = lower(trim(l.text))) as published_positions,
    (select count(*) from prod where prod.cik = l.cik and prod.ind = lower(trim(l.text))) as production_rows,
    null::bigint as production_rows_matched_capture_equal
from lists l
union all
select c.cik, c.rule, c.text,
    (select count(*) from pos where pos.cik = c.cik and pos.report_date <= cast(regexp_extract(c.text, '(\d{4}-\d{2}-\d{2})', 1) as date)),
    (select count(*) from prod where prod.cik = c.cik and prod.report_date <= cast(regexp_extract(c.text, '(\d{4}-\d{2}-\d{2})', 1) as date)),
    null
from carry c
union all
select f.cik, f.rule, left(f.pattern, 60) || '...',
    null,
    (select count(*) from prod where prod.cik = f.cik and regexp_matches(prod.bdc_investment_identifier, f.pattern)),
    (select count(*) from prod where prod.cik = f.cik and regexp_matches(prod.bdc_investment_identifier, f.pattern)
        and prod.ind = lower(trim(regexp_extract(prod.bdc_investment_identifier, f.pattern, 1))))
from ifr f
order by 1, 2, 4 desc nulls last, 3
