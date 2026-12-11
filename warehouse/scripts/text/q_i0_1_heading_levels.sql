-- Slice I measure 1: per fund and heading level, distinct texts, positions, and how often the heading text equals
-- production's extracted_industry (case-folded, trimmed). Published positions with a printed row.
with pos as (
    select r.accession, r.context_id, r.cik
    from int_row_corrected r where r.is_published
)
, prod as (
    select accession_number as accession, src_context_id as context_id, lower(trim(extracted_industry)) as ind
    from stg_holdings
)
, h as (
    select p.cik, h.heading_level, h.accession, h.context_id, lower(trim(h.text)) as t
    from int_position_heading h join pos p using (accession, context_id)
)
select h.cik, h.heading_level, count(*) as positions, count(distinct h.t) as texts,
       count(*) filter (where pr.ind = h.t) as eq_prod,
       round(100.0 * count(*) filter (where pr.ind = h.t) / count(*), 1) as pct_eq
from h left join prod pr using (accession, context_id)
group by 1, 2 order by 1, 2
