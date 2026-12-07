-- Slice I task I5b: positions with no cache entry (company_status no_cache_entry, int_industry_company_gics) per fund and
-- quarter, with the fund's positions that quarter, the share, the distinct keys and the five keys with most positions. The
-- full list is docs/i5b_company_gics_no_cache_entry.csv (scripts/text/i5b_export_no_cache_entry.py). Read only.
with k as (
    select cik, report_date, company_name_key, count(*) as n
    from main.int_industry_company_gics where company_status = 'no_cache_entry'
    group by 1, 2, 3
)
, top_keys as (
    select cik, report_date, string_agg(company_name_key || ' (' || n || ')', '; ' order by n desc, company_name_key) as top_keys
    from (select *, row_number() over (partition by cik, report_date order by n desc, company_name_key) as rn from k)
    where rn <= 5
    group by 1, 2
)
select c.cik
    , case c.cik when '0001287750' then 'Ares' when '0001803498' then 'BCRED' when '0001812554' then 'Blue Owl'
                 when '0001837532' then 'Apollo' when '0001838126' then 'HPS' else c.cik end as fund
    , c.report_date
    , count(*) as positions
    , count(*) filter (where c.company_status = 'no_cache_entry') as no_cache_entry
    , round(100.0 * count(*) filter (where c.company_status = 'no_cache_entry') / count(*), 1) as no_cache_entry_pct
    , count(distinct c.company_name_key) filter (where c.company_status = 'no_cache_entry') as keys_no_cache_entry
    , any_value(t.top_keys) as top_keys
from main.int_industry_company_gics c
left join top_keys t on t.cik = c.cik and t.report_date = c.report_date
group by c.cik, c.report_date
order by c.cik, c.report_date
