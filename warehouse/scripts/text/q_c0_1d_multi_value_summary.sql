-- C0 section 1: per fund, how many distinct printed instrument texts exist, and how many of them map to more than one production category, lien or instrument type (null is not a value), and positions in those texts.
with p as (select cik, accession, context_id from int_row_corrected where is_published),
i as (select accession, context_id, value from int_name_corrected where field = 'instrument_text' and is_published),
f as (select cik, accession_number a, src_context_id c, asset_category_as_read cat, lien_position_as_read lien, instrument_type_as_read typ from fact_observation),
j as (
  select p.cik, lower(trim(regexp_replace(i.value, '\s+', ' ', 'g'))) k, f.cat, f.lien, f.typ
  from p join i using (accession, context_id) join f on f.cik = p.cik and f.a = p.accession and f.c = p.context_id
),
a as (select cik, k, count(*) n, count(distinct cat) cn, count(distinct lien) ln, count(distinct typ) tn from j group by cik, k)
select cik, count(*) texts_with_prod_rows, count(*) filter (where cn > 1) multi_category, count(*) filter (where ln > 1) multi_lien,
       count(*) filter (where tn > 1) multi_type, count(*) filter (where cn > 1 or ln > 1) multi_category_or_lien,
       sum(n) filter (where cn > 1 or ln > 1) positions_in_multi_category_or_lien
from a group by cik order by cik
