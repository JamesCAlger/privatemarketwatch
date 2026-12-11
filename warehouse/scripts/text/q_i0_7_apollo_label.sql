-- Slice I measure 7: Apollo, label heading part (level 1 = industry) against the printed level-1 heading.
with lp as (
    select accession, context_id, lower(trim(text)) t from int_label_part where part = 'heading_text' and level = 1
)
, h as (
    select accession, context_id, lower(trim(text)) t from int_position_heading where heading_level = 1
)
, pos as (select accession, context_id from int_row_corrected where is_published and cik = '0001837532')
select
    count(*) positions,
    count(lp.t) with_label_industry,
    count(h.t) with_heading_industry,
    count(*) filter (where lp.t = h.t) equal,
    count(*) filter (where lp.t <> h.t) differ,
    count(*) filter (where lp.t is null and h.t is not null) heading_only,
    count(*) filter (where lp.t is not null and h.t is null) label_only
from pos p
left join lp using (accession, context_id)
left join h using (accession, context_id)
