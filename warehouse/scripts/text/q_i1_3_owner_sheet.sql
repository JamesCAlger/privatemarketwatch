-- Slice I task I1, the owner sheet (CSV docs/i1_industry_headings.csv, written by scripts/text/i1_export_sheet.py): per fund,
-- each distinct text at the fund's industry level as int_industry_heading_match reads it (heading_text: macro industry_text,
-- " (continued)" and footnote marks removed, white space runs one space, case kept), with published positions, first and last
-- quarter, the rule decision (industry, or the not_industry kind) and the rules, and production's industry on those rows
-- (stg_holdings.extracted_industry joined on accession and context, white space collapsed, one value per position; the
-- commonest value and its share of the positions that have a production row with an industry).
-- owner_question, computed, never a decision: 'vehicle_or_financing_text' for a text read as an industry that matches the I0
-- borderline pattern (q_i0_13 / q_i0_14: asset backed, asset based, special purpose, fund finance, investment fund, financing);
-- 'production_reads_section_as_industry' for a not_industry text whose commonest production industry equals the text, or one
-- holds the other (case-folded: "Structured Finance" in "Structured Finance Investments"); empty otherwise. Positions with
-- no heading at the level (no_heading_at_level) are counted in one row per fund with an empty text. Read only.
with prod as (
    select accession_number as accession, src_context_id as context_id
        , mode(nullif(trim(regexp_replace(extracted_industry, '\s+', ' ', 'g')), '')) as ind
    from stg_holdings
    group by 1, 2
)

, m as (
    select m.cik, m.heading_level, m.report_date, m.rule_id, coalesce(m.heading_text, '') as industry_level_text
        , case when m.heading_reading = 'not_industry' then m.not_industry_kind else m.heading_reading end as rule_decision
        , p.ind, p.accession is not null as has_prod_row
    from int_industry_heading_match m
    left join prod p on p.accession = m.accession and p.context_id = m.context_id
)

, grouped as (
    select cik, heading_level, industry_level_text, rule_decision
        , count(*) as positions, min(report_date) as first_quarter, max(report_date) as last_quarter
        , count(distinct report_date) as quarters
        , string_agg(distinct rule_id, '|' order by rule_id) as rule_ids
        , count(*) filter (where has_prod_row) as production_rows
        , count(ind) as production_with_industry
    from m
    group by cik, heading_level, industry_level_text, rule_decision
)

, prod_counts as (
    select cik, heading_level, industry_level_text, rule_decision, ind, count(*) as n
    from m
    where ind is not null
    group by cik, heading_level, industry_level_text, rule_decision, ind
)

, top_prod as (
    select *
        , row_number() over (partition by cik, heading_level, industry_level_text, rule_decision order by n desc, ind) as rk
    from prod_counts
)

select g.cik
    , case g.cik when '0001287750' then 'Ares' when '0001803498' then 'BCRED' when '0001812554' then 'Blue Owl'
                 when '0001837532' then 'Apollo' when '0001838126' then 'HPS' else g.cik end as fund
    , g.heading_level, g.industry_level_text, g.rule_decision, g.positions, g.first_quarter, g.last_quarter, g.quarters
    , g.rule_ids, g.production_rows, g.production_with_industry
    , t.ind as production_top_industry, t.n as production_top_positions
    , round(100.0 * t.n / nullif(g.production_with_industry, 0), 1) as production_top_pct
    , case
        when g.rule_decision = 'industry'
         and regexp_matches(lower(g.industry_level_text), 'asset backed|asset based|special purpose|fund finance|investment fund|^financing$')
            then 'vehicle_or_financing_text'
        when g.rule_decision in ('cash', 'commitments', 'joint_venture', 'section', 'structured_finance', 'vehicle_or_financing')
         and (contains(lower(g.industry_level_text), lower(t.ind)) or contains(lower(t.ind), lower(g.industry_level_text)))
            then 'production_reads_section_as_industry'
        else ''
      end as owner_question
from grouped g
left join top_prod t
    on t.cik = g.cik and t.heading_level is not distinct from g.heading_level and t.industry_level_text = g.industry_level_text
    and t.rule_decision = g.rule_decision and t.rk = 1
order by g.cik, g.rule_decision <> 'industry', g.positions desc, g.industry_level_text
