-- C0 section 2 (fix round 1, for task C3): per fund and quarter, published positions with two class-worded heading texts above them, and how many of those pairs have two different class texts (same_class_text false, see q_c0_2f). A position with three class-worded headings counts in each pair.
with hd as (
  select h.accession, h.context_id, h.heading_level lv,
         trim(regexp_replace(lower(trim(regexp_replace(regexp_replace(h.text, '\s*\(continued\)?', '', 'gi'), '(\s*\(\d{1,2}\))+\s*$', '', 'g'))), '\s+', ' ', 'g')) k
  from int_position_heading h
),
ch as (select * from hd where regexp_matches(k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated') and not regexp_matches(k, 'real estate investment trusts')),
p as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
pr as (
  select p.cik, p.report_date rd, a.lv lv_a, a.k text_a, b.lv lv_b, b.k text_b,
         regexp_replace(a.k, '\s*-?\s*(non-)?controlled/(non-)?affiliated.*$', '') = regexp_replace(b.k, '\s*-?\s*(non-)?controlled/(non-)?affiliated.*$', '') as same_class_text
  from p join ch a using (accession, context_id) join ch b on b.accession = a.accession and b.context_id = a.context_id and b.lv > a.lv
)
select cik, rd as report_date, count(*) as pairs, count(*) filter (where not same_class_text) as pairs_with_different_class_texts, count(distinct text_a || ' > ' || text_b) as distinct_text_pairs
from pr group by all order by cik, rd
