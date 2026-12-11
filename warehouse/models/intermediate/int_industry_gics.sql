-- Text slice I task I5 (2026-12-07): the GICS roll-up of each published position's industry text (text path). One row per
-- position of int_industry_read (published after corrections, all quarters): (accession, context_id).
--
-- The fund's industry_filled (printed, or the same issuer's printed industry in the same or nearest other filing; never a
-- production value) is mapped through the fund's industry_gics rule in force at the report date whose industry_key equals the
-- text's key (macro page_heading_key of macro industry_text: case, white space, " (continued)" and footnote marks do not
-- count; any other difference does: "Software & Services" is not "Software"). Nothing else maps: a text with no rule is not
-- guessed. No production GICS value, label cache or company cache is on this model's path (the rules were drafted from
-- production's label cache by a script, outside the build). Production's holdings (stg_holdings) are upstream only through the
-- correction target bridge (int_correction_target, under int_row_corrected), which uses production to locate the row a
-- correction targets. The company path (production's company cache, task I5b, int_industry_company_gics) is a separate set of
-- columns, never merged here.
--   gics_status   mapped (exactly one rule in force), unmapped (industry_filled and no rule: listed per fund under a ceiling,
--                 test industry_gics_unmapped_fund_ceiling), several_rules (more than one rule in force: the loader refuses it,
--                 so 0 is expected; counted with unmapped by the ceiling test), no_industry (no industry_filled)
--   text_gics_*   the rule's sector, industry group and sub-industry (null where the text names none) when mapped, else null
--   grade         untested on every row: the rules are drafts the owner has not accepted (docs/i5_industry_gics.csv)
with r as (
    select accession, context_id, cik, report_date, industry_filled
        , case when industry_filled is not null then {{ page_heading_key(industry_text('industry_filled')) }} end as industry_key
    from {{ ref('int_industry_read') }}
)

, hits as (
    select r.accession, r.context_id, count(g.rule_id) as rules_in_force, min(g.rule_id) as only_rule_id
    from r
    left join {{ ref('int_industry_gics_rule') }} g
        on g.cik = r.cik and g.industry_key = r.industry_key and {{ industry_rule_in_force('g', 'r.report_date') }}
    group by r.accession, r.context_id
)

select
    r.accession
    , r.context_id
    , r.cik
    , r.report_date
    , r.industry_filled
    , r.industry_key
    , h.rules_in_force
    , case when h.rules_in_force = 1 then h.only_rule_id end as rule_id
    , case
        when r.industry_filled is null then 'no_industry'
        when h.rules_in_force = 1 then 'mapped'
        when h.rules_in_force > 1 then 'several_rules'
        else 'unmapped'
      end as gics_status
    , case when h.rules_in_force = 1 then g.gics_sector end as text_gics_sector
    , case when h.rules_in_force = 1 then g.gics_industry_group end as text_gics_industry_group
    , case when h.rules_in_force = 1 then g.gics_sub_industry end as text_gics_sub_industry
    , case when h.rules_in_force = 1 then g.draft_source end as draft_source
    , 'untested' as grade
from r
join hits h on h.accession = r.accession and h.context_id = r.context_id
left join {{ ref('int_industry_gics_rule') }} g on g.rule_id = h.only_rule_id and h.rules_in_force = 1
