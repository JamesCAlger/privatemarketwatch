-- C0 section 2: inventory of heading texts per fund and heading level (int_position_heading; "(continued)" and trailing bracketed footnote digits removed, case-folded and space-collapsed for grouping, one verbatim spelling kept), over published positions after corrections: positions under each text, fair value in the fund's latest quarter (int_field_corrected), first and last quarter, production's category, lien and type on the same positions (most common non-null value, ties by value; distinct non-null count), and role_guess read from the text alone. role_guess: class_and_affiliation (a class word and an affiliation word), class (class word only), affiliation (affiliation word only), jv_or_cash, else industry_or_brand (neither: the per-fund reading in the baseline section 2 says which). A text-pattern guess, not a reading of the filing. Source of the CSV c0_heading_text_inventory.csv.
with p as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
hd as (
  select accession, context_id, heading_level,
         trim(regexp_replace(lower(trim(regexp_replace(regexp_replace(text, '\s*\(continued\)?', '', 'gi'), '(\s*\(\d{1,2}\))+\s*$', '', 'g'))), '\s+', ' ', 'g')) k, text
  from int_position_heading
),
fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value'),
f as (select cik, accession_number a, src_context_id c, asset_category_as_read cat, lien_position_as_read lien, instrument_type_as_read typ from fact_observation),
j as (
  select p.cik, hd.heading_level, hd.k, hd.text verbatim, p.report_date, f.a is not null has_prod, fv.fair_value, f.cat, f.lien, f.typ
  from p join hd using (accession, context_id)
       left join f on f.cik = p.cik and f.a = p.accession and f.c = p.context_id
       left join fv on fv.accession = p.accession and fv.context_id = p.context_id
),
lq as (select cik, max(report_date) lq from p group by cik),
c1 as (select cik, heading_level, k, cat v, count(*) n from j where cat is not null group by all),
c2 as (select cik, heading_level, k, lien v, count(*) n from j where lien is not null group by all),
c3 as (select cik, heading_level, k, typ v, count(*) n from j where typ is not null group by all),
t1 as (select cik, heading_level, k, arg_max(v, n order by v desc) top, count(*) dn from c1 group by all),
t2 as (select cik, heading_level, k, arg_max(v, n order by v desc) top, count(*) dn from c2 group by all),
t3 as (select cik, heading_level, k, arg_max(v, n order by v desc) top, count(*) dn from c3 group by all),
a as (
  select j.cik, j.heading_level, j.k, min(j.verbatim) as text, count(*) positions,
         sum(j.fair_value) filter (where j.report_date = lq.lq) fair_value_latest,
         min(j.report_date) first_quarter, max(j.report_date) last_quarter, count(*) filter (where j.has_prod) positions_with_prod
  from j join lq using (cik) group by j.cik, j.heading_level, j.k
)
select a.cik, a.heading_level, a.text, a.positions, a.fair_value_latest, a.first_quarter, a.last_quarter,
       t1.top prod_category_top, coalesce(t1.dn, 0) prod_category_n, t2.top prod_lien_top, coalesce(t2.dn, 0) prod_lien_n,
       t3.top prod_type_top, coalesce(t3.dn, 0) prod_type_n, a.positions_with_prod,
       case
         when regexp_matches(a.k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated')
              and not regexp_matches(a.k, 'real estate investment trusts') and regexp_matches(a.k, 'controlled|affiliated') then 'class_and_affiliation'
         when regexp_matches(a.k, 'lien|debt|equity|secured|structured finance|unsecured|loan|preferred|warrant|subordinated')
              and not regexp_matches(a.k, 'real estate investment trusts') then 'class'
         when regexp_matches(a.k, 'joint venture|cash and cash') and not regexp_matches(a.k, 'excluding') then 'jv_or_cash'
         when regexp_matches(a.k, 'controlled|affiliated') then 'affiliation'
         else 'industry_or_brand' end as role_guess
from a left join t1 using (cik, heading_level, k) left join t2 using (cik, heading_level, k) left join t3 using (cik, heading_level, k)
order by a.cik, a.heading_level, a.positions desc, a.text
