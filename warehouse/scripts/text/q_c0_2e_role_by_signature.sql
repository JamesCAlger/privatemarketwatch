-- C0 section 2: per fund, table signature (int_page_schedule.table_signature of the table holding the position's printed row) and heading level: quarters, positions, and the primary role (text-pattern role_guess) with its share and the full mix. A signature whose level carries more than one role is a level that does not hold one meaning under that signature.
with p as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
hd as (
  select accession, context_id, heading_level,
         trim(regexp_replace(lower(trim(regexp_replace(regexp_replace(text, '\s*\(continued\)?', '', 'gi'), '(\s*\(\d{1,2}\))+\s*$', '', 'g'))), '\s+', ' ', 'g')) k
  from int_position_heading
),
pp as (select accession, context_id, table_index from int_page_position where placement_status = 'one_row'),
sg as (select accession, table_index, table_signature from int_page_schedule),
j as (select p.cik, sg.table_signature sig, hd.heading_level lv, p.report_date rd, hd.k from p join hd using (accession, context_id) join pp using (accession, context_id) join sg using (accession, table_index)),
r as (select cik, sig, lv, rd, case
         when regexp_matches(k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated')
              and not regexp_matches(k, 'real estate investment trusts') and regexp_matches(k, 'controlled|affiliated') then 'class_and_affiliation'
         when regexp_matches(k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated')
              and not regexp_matches(k, 'real estate investment trusts') then 'class'
         when regexp_matches(k, 'joint venture|cash and cash') and not regexp_matches(k, 'excluding') then 'jv_or_cash'
         when regexp_matches(k, 'controlled|affiliated') then 'affiliation'
         else 'industry_or_brand' end as role from j),
c as (select cik, sig, lv, role, count(*) n, count(distinct rd) q, min(rd) f, max(rd) l from r group by all)
select cik, sig as table_signature, lv as heading_level, min(f) first_quarter, max(l) last_quarter, sum(n) positions,
       arg_max(role, n order by role) primary_role, round(100.0 * max(n) / sum(n), 1) primary_share_pct,
       string_agg(role || ':' || n, ', ' order by n desc) mix
from c group by cik, sig, lv order by cik, min(f), lv
