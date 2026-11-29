-- C0 section 1: printed instrument texts whose positions map to more than one production category or more than one production lien (fact_observation asset_category_as_read, lien_position_as_read), with the values and positions behind each. Null production values are not counted as a value.
with p as (select cik, accession, context_id from int_row_corrected where is_published),
i as (select accession, context_id, value from int_name_corrected where field = 'instrument_text' and is_published),
f as (select cik, accession_number a, src_context_id c, asset_category_as_read cat, lien_position_as_read lien from fact_observation),
j as (
  select p.cik, lower(trim(regexp_replace(i.value, '\s+', ' ', 'g'))) k, i.value verbatim, f.cat, f.lien
  from p join i using (accession, context_id) join f on f.cik = p.cik and f.a = p.accession and f.c = p.context_id
),
cv as (select cik, k, cat, lien, count(*) n from j group by all),
a as (
  select cik, k, min(verbatim) as text,
         count(distinct cat) cat_n, count(distinct lien) lien_n, count(*) positions_with_prod
  from j group by cik, k
),
lc as (select cik, k, string_agg(cat || ':' || n, ', ' order by n desc) lst from (select cik, k, cat, sum(n) n from cv where cat is not null group by all) group by cik, k),
ll as (select cik, k, string_agg(lien || ':' || n, ', ' order by n desc) lst from (select cik, k, lien, sum(n) n from cv where lien is not null group by all) group by cik, k)
select a.cik, a.text, a.positions_with_prod, a.cat_n, lc.lst as categories, a.lien_n, ll.lst as liens
from a left join lc using (cik, k) left join ll using (cik, k)
where a.cat_n > 1 or a.lien_n > 1
order by a.cik, a.positions_with_prod desc
