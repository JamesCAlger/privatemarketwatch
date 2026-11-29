-- C0 section 2: every (fund, heading level, quarter) where the primary role (by position count, text-pattern role_guess) differs from the previous quarter's, or where no single role holds 90 pct of the level's positions in that quarter (a mixed level). A level that changes meaning between filings shows here.
with p as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
hd as (
  select accession, context_id, heading_level,
         trim(regexp_replace(lower(trim(regexp_replace(regexp_replace(text, '\s*\(continued\)?', '', 'gi'), '(\s*\(\d{1,2}\))+\s*$', '', 'g'))), '\s+', ' ', 'g')) k
  from int_position_heading
),
j as (select p.cik, hd.heading_level lv, p.report_date rd, hd.k from p join hd using (accession, context_id)),
r as (select cik, lv, rd, case
         when regexp_matches(k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated')
              and not regexp_matches(k, 'real estate investment trusts') and regexp_matches(k, 'controlled|affiliated') then 'class_and_affiliation'
         when regexp_matches(k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated')
              and not regexp_matches(k, 'real estate investment trusts') then 'class'
         when regexp_matches(k, 'joint venture|cash and cash') and not regexp_matches(k, 'excluding') then 'jv_or_cash'
         when regexp_matches(k, 'controlled|affiliated') then 'affiliation'
         else 'industry_or_brand' end as role from j),
c as (select cik, lv, rd, role, count(*) n from r group by all),
w as (
  select cik, lv, rd, sum(n) positions, arg_max(role, n order by role) primary_role, max(n) primary_n,
         string_agg(role || ':' || n, ', ' order by n desc) mix
  from c group by cik, lv, rd
),
x as (select *, lag(primary_role) over (partition by cik, lv order by rd) prev from w)
select cik, lv as heading_level, rd as report_date, positions, primary_role, prev as previous_primary_role,
       case when prev is not null and prev <> primary_role then 'primary_role_changed' else 'mixed_level' end as why, mix
from x where (prev is not null and prev <> primary_role) or primary_n < 0.9 * positions
order by cik, lv, rd
