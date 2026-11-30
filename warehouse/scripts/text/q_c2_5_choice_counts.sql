-- Text slice C task C2 fix round 1: the counts behind owner choices 4, 7, 8 and 12, measured by position (not by inventory
-- row). Positions: int_page_name_cell (one row per published position with a printed row); production values from
-- fact_observation (published), joined on accession and context. A position under two matching headings counts once.
-- (a) other secured: positions with any heading containing "other secured", by production lien.
-- (b) CLO equity: positions with a heading containing "structured finance" and "equity instrument", by production category.
-- (c) certificates: positions whose cell text contains "certificate", by production category and lien.
-- (d) interests: positions whose cell text names an interest (word "interest(s)" or "partnership"), by production category.
with pos as (
    select c.accession, c.context_id, lower(coalesce(c.instrument_text, '')) as t
    from int_page_name_cell c
)
, prod as (
    select accession_number as accession, src_context_id as context_id,
           coalesce(nullif(asset_category_as_read, ''), '(empty)') as cat,
           coalesce(nullif(lien_position_as_read, ''), '(empty)') as lien
    from fact_observation where is_published
)
, other_secured as (
    select distinct accession, context_id from int_position_heading where lower(text) like '%other secured%'
)
, clo_equity as (
    select distinct accession, context_id from int_position_heading
    where lower(text) like '%structured finance%' and lower(text) like '%equity instrument%'
)
select '(a) other secured' as grp, coalesce(p.lien, '(no production row)') as prod_value, count(*) as positions
from other_secured s left join prod p using (accession, context_id) group by all
union all
select '(b) clo equity heading', coalesce(p.cat, '(no production row)'), count(*)
from clo_equity s left join prod p using (accession, context_id) group by all
union all
select '(c) certificate', coalesce(p.cat || ' / ' || p.lien, '(no production row)'), count(*)
from pos s left join prod p using (accession, context_id) where s.t like '%certificate%' group by all
union all
select '(d) interest', coalesce(p.cat, '(no production row)'), count(*)
from pos s left join prod p using (accession, context_id)
where regexp_matches(s.t, '\binterests?\b') or s.t like '%partnership%' group by all
order by 1, 3 desc
