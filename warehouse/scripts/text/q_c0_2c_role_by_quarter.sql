-- C0 section 2: per fund, heading level and quarter, published positions under a heading at that level by role_guess (text pattern, same rule as q_c0_2b), the primary role (most positions) with its share, and the previous quarter's primary role. A level whose primary role differs from the previous quarter's is listed by q_c0_2d.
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
  select cik, lv, rd, sum(n) positions,
         sum(n) filter (where role = 'class') n_class, sum(n) filter (where role = 'class_and_affiliation') n_class_and_affiliation,
         sum(n) filter (where role = 'affiliation') n_affiliation, sum(n) filter (where role = 'jv_or_cash') n_jv_or_cash,
         sum(n) filter (where role = 'industry_or_brand') n_industry_or_brand,
         arg_max(role, n order by role) primary_role, max(n) primary_n
  from c group by cik, lv, rd
)
select cik, lv as heading_level, rd as report_date, positions, coalesce(n_class,0) n_class, coalesce(n_class_and_affiliation,0) n_class_and_affiliation,
       coalesce(n_affiliation,0) n_affiliation, coalesce(n_jv_or_cash,0) n_jv_or_cash, coalesce(n_industry_or_brand,0) n_industry_or_brand,
       primary_role, round(100.0 * primary_n / positions, 1) primary_share_pct,
       lag(primary_role) over (partition by cik, lv order by rd) previous_primary_role
from w order by cik, lv, rd
