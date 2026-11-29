-- C0 section 2 (fix round 1, for task C3): published positions that have two class-worded heading texts above them (class word list as in q_c0_2b; two different heading levels), by fund and text pair: positions, quarters, first and last quarter, and same_class_text (the two texts are equal once an affiliation phrase "- non-controlled/non-affiliated" is removed: the same class printed twice, as BCRED does from 2023-06-30). A pair with same_class_text false is two class texts that differ (a combination rule is needed, not a first match). Text-pattern read.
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
select cik, text_a as upper_level_text, text_b as lower_level_text, same_class_text, count(*) positions, count(distinct rd) as n_quarters, min(rd) first_quarter, max(rd) last_quarter
from pr group by all order by cik, same_class_text, positions desc
