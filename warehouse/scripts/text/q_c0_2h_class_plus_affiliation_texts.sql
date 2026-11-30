-- C0 section 2 (fix round 1, for task C3): per fund, the number of distinct heading texts (cleaned and case-folded as in q_c0_2b) that combine a class word with an affiliation phrase (controlled or affiliated), the number of distinct class parts they reduce to once the affiliation phrase is removed, and the positions under them.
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
select p.cik, count(distinct hd.k) as distinct_class_plus_affiliation_texts,
       count(distinct regexp_replace(hd.k, '\s*-?\s*(non-)?controlled/(non-)?affiliated.*$', '')) as distinct_class_parts,
       count(*) as heading_rows_under_published_positions
from hd join p using (accession, context_id)
where regexp_matches(hd.k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated') and not regexp_matches(hd.k, 'real estate investment trusts') and regexp_matches(hd.k, 'controlled|affiliated')
group by p.cik order by p.cik
