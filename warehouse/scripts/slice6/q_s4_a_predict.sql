-- Slice 6 S4 design, part A: a PREDICTION of what the Part A rule would decide on every spread_with_pik position.
-- M (the printed total margin) is int_text_rate_read.spread where the reader holds it (sum_of_legs, cash_leg_only);
-- elsewhere it is estimated here by a regex on the printed rate text (NOT a reader, for counting only):
--   'X+A% (B% PIK)'                     M = A        (one fund to 2024-12-31; the total is printed first)
--   'X+N (includes B% PIK)' (any case)  M = N / 100  (one fund; the total in basis points includes the PIK part)
--   'X+N [Cash] plus B% PIK'            M = N / 100 + B
--   two PIK figures, or no code         not estimated
-- Decision: M = T+P and not T -> spread T+P; M = T and not T+P -> spread T; else unresolved, with the cause.
-- T = spread tag (percent, as normalised; filed x 100 where no normalised value), P = PIK rate as published
-- (a correction may supply it). Tolerance 0.011. Per fund, decision, and source of M; latest-date
-- positions and fair value (each fund's own latest published report date). Read-only.
with u as (
    select accession, context_id, cik, report_date
    from main.int_observation_field
    where field = 'spread' and status_class = 'unresolved'
), f as (
    select accession, context_id
         , any_value(coalesce(value_normalised, value_filed * 100)) filter (where field = 'spread') as t
         , any_value(value) filter (where field = 'pik_rate') as p
         , any_value(value_filed) filter (where field = 'pik_rate') as p_filed
         , any_value(value) filter (where field = 'fair_value') as fv
    from main.int_field_corrected where field in ('spread', 'pik_rate', 'fair_value') group by all
), pop as (
    select u.*, f.t, f.p, f.fv from u join f using (accession, context_id) where f.t > 0 and f.p > 0
), rc as (
    select distinct cik, table_signature, header_signature from main.int_text_rate_rule where action = 'rate_column'
), txt as (
    select p.accession, p.context_id, string_agg(c.text, ' | ' order by c.col_start) as rate_text
    from pop p
    join main.int_page_position pp on pp.accession = p.accession and pp.context_id = p.context_id and pp.placement_status = 'one_row'
    join main.int_text_cell c on c.accession = pp.accession and c.row_index = pp.row_index
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    group by all
), last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
), m as (
    select p.*, x.rate_text, r.spread_status, l.last_date
         , case
             when r.spread_status in ('sum_of_legs', 'cash_leg_only') then 'reader'
             when regexp_matches(x.rate_text, '(?i)PIK.*PIK') then 'not estimated: two PIK figures'
             when regexp_matches(x.rate_text, '^[A-Za-z]+ ?\+ ?[0-9.]+% \([0-9.]+% PIK\)$') then 'regex A% (B% PIK)'
             when regexp_matches(x.rate_text, '(?i)^[A-Za-z]+ ?\+ ?[0-9]+( Cash)? \(includes [0-9.]+% PIK\)') then 'regex N (includes B% PIK)'
             when regexp_matches(x.rate_text, '(?i)^[A-Za-z]+ ?\+ ?[0-9]+( Cash)? plus [0-9.]+% PIK') then 'regex N cash plus B% PIK'
             else 'not estimated: other shape' end as m_source
         , case
             when r.spread_status in ('sum_of_legs', 'cash_leg_only') then r.spread
             when regexp_matches(x.rate_text, '(?i)PIK.*PIK') then null
             when regexp_matches(x.rate_text, '^[A-Za-z]+ ?\+ ?[0-9.]+% \([0-9.]+% PIK\)$')
                 then cast(regexp_extract(x.rate_text, '\+ ?([0-9.]+)%', 1) as double)
             when regexp_matches(x.rate_text, '(?i)^[A-Za-z]+ ?\+ ?[0-9]+( Cash)? \(includes [0-9.]+% PIK\)')
                 then cast(regexp_extract(x.rate_text, '\+ ?([0-9]+)', 1) as double) / 100
             when regexp_matches(x.rate_text, '(?i)^[A-Za-z]+ ?\+ ?[0-9]+( Cash)? plus [0-9.]+% PIK')
                 then cast(regexp_extract(x.rate_text, '\+ ?([0-9]+)', 1) as double) / 100
                      + cast(regexp_extract(x.rate_text, '(?i)plus ([0-9.]+)% PIK', 1) as double)
           end as m_value
    from pop p
    left join txt x using (accession, context_id)
    left join main.int_text_rate_read r using (accession, context_id)
    join last l on l.cik = p.cik
), d as (
    select *
         , case
             when m_value is null then 'unresolved: printed total not read'
             when spread_status = 'cash_leg_only' then 'unresolved: PIK leg tagged, not read on the page'
             when abs(m_value - (t + p)) <= 0.011 and abs(m_value - t) > 0.011 then 'spread = T+P'
             when abs(m_value - t) <= 0.011 and abs(m_value - (t + p)) > 0.011 and p <= t + 0.011 then 'spread = T'
             when abs(m_value - t) <= 0.011 and p > t + 0.011 then 'unresolved: PIK above the printed total'
             else 'unresolved: printed total is neither T nor T+P' end as decision
    from m
)
select cik, decision, m_source
     , count(*) as positions
     , count(*) filter (where report_date = last_date) as positions_latest
     , round(sum(fv) filter (where report_date = last_date) / 1e6, 1) as fv_latest_musd
     , arg_min(rate_text, report_date) as example_text
     , arg_min(round(t, 4) || ' / ' || round(p, 4), report_date) as example_t_p
from d
group by all
order by 1, 2, 3
