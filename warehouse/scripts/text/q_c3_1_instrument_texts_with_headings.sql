-- C3 working list: every distinct published instrument text per fund (key = lower(value) of int_name_corrected, the published value after corrections, already name_norm'd), positions, first and last quarter, one verbatim spelling, and the heading texts that sit above its positions (all levels, most common three with counts). Used to write the mapping; reads no production value.
with i as (select cik, accession, context_id, report_date, value from int_name_corrected where field = 'instrument_text' and is_published and value is not null),
h as (select accession, context_id, string_agg(text, ' >> ' order by heading_level) path from int_position_heading group by 1, 2),
j as (select i.*, lower(i.value) k, coalesce(h.path, '(no heading)') path from i left join h using (accession, context_id)),
hp as (select cik, k, path, count(*) n from j group by all),
hr as (select cik, k, string_agg(n || 'x ' || path, ' || ' order by n desc, path) filter (where rn <= 3) paths, count(*) npaths
       from (select *, row_number() over (partition by cik, k order by n desc, path) rn from hp) group by 1, 2)
select j.cik, min(j.value) text_printed, count(*) positions, min(report_date) fq, max(report_date) lq, hr.npaths, hr.paths
from j join hr using (cik, k) group by j.cik, j.k, hr.npaths, hr.paths order by j.cik, positions desc
