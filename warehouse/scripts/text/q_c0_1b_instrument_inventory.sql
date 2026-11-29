-- C0 section 1: inventory of printed instrument texts (published value after corrections, case-folded and space-collapsed for grouping, one verbatim spelling kept) per fund, with positions, fair value (int_field_corrected, after corrections) in the fund's latest quarter, first and last quarter, and production's category, lien and type on the same positions (most common non-null value, ties broken by value; number of distinct non-null values). Positions with no instrument text form one row with text '(no instrument text)'. Source of the CSV c0_instrument_text_inventory.csv.
with p as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
i as (select accession, context_id, value from int_name_corrected where field = 'instrument_text' and is_published),
fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value'),
f as (select cik, accession_number a, src_context_id c, asset_category_as_read cat, lien_position_as_read lien, instrument_type_as_read typ from fact_observation),
j as (
  select p.cik, p.report_date, coalesce(lower(trim(regexp_replace(i.value, '\s+', ' ', 'g'))), '(no instrument text)') k, i.value verbatim,
         f.a is not null has_prod, fv.fair_value, f.cat, f.lien, f.typ
  from p left join i using (accession, context_id)
       left join f on f.cik = p.cik and f.a = p.accession and f.c = p.context_id
       left join fv on fv.accession = p.accession and fv.context_id = p.context_id
),
lq as (select cik, max(report_date) lq from j group by cik),
c1 as (select cik, k, cat v, count(*) n from j where cat is not null group by all),
c2 as (select cik, k, lien v, count(*) n from j where lien is not null group by all),
c3 as (select cik, k, typ v, count(*) n from j where typ is not null group by all),
t1 as (select cik, k, arg_max(v, n order by v desc) top, count(*) dn from c1 group by cik, k),
t2 as (select cik, k, arg_max(v, n order by v desc) top, count(*) dn from c2 group by cik, k),
t3 as (select cik, k, arg_max(v, n order by v desc) top, count(*) dn from c3 group by cik, k),
a as (
  select j.cik, j.k, coalesce(min(j.verbatim), '(no instrument text)') as text, count(*) positions,
         sum(j.fair_value) filter (where j.report_date = lq.lq) fair_value_latest,
         min(j.report_date) first_quarter, max(j.report_date) last_quarter, count(*) filter (where j.has_prod) positions_with_prod
  from j join lq using (cik) group by j.cik, j.k
)
select a.cik, a.text, a.positions, a.fair_value_latest, a.first_quarter, a.last_quarter,
       t1.top prod_category_top, coalesce(t1.dn, 0) prod_category_n, t2.top prod_lien_top, coalesce(t2.dn, 0) prod_lien_n,
       t3.top prod_type_top, coalesce(t3.dn, 0) prod_type_n, a.positions_with_prod
from a left join t1 on t1.cik = a.cik and t1.k = a.k left join t2 on t2.cik = a.cik and t2.k = a.k left join t3 on t3.cik = a.cik and t3.k = a.k
order by a.cik, a.positions desc, a.text
