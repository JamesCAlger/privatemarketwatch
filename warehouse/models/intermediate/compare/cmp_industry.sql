-- Text slice I task I7 (2026-12-07): this layer's industry and sectors against production's, position by position and field by field,
-- with ONE cause for every difference. One row per published position (int_industry_corrected, after the industry corrections) and field.
--
-- Fields (this layer -> production, stg_holdings):
--   industry_text    int_industry_corrected.industry_text (printed only)         -> extracted_industry
--   industry_filled  int_industry_corrected.industry_filled (printed, or the same issuer's printed industry) -> extracted_industry
--   sector           int_industry_gics.text_gics_sector (the text path)          -> gics_sector
--   industry_group   int_industry_gics.text_gics_industry_group                  -> the industry group of gics_sub_industry
--   sub_industry     int_industry_gics.text_gics_sub_industry                    -> gics_sub_industry
--   company_sector   int_industry_company_gics.company_gics_sector (the company path, production's company cache by the
--                    warehouse's exact issuer key)                               -> gics_sector
-- Production does not store its industry group or GICS industry: its industry group is DERIVED here from its sub-industry through the
-- seed gics_hierarchy (null where it has no sub-industry or the sub-industry is not in the seed). Production's gics_sector is the sector of
-- its sub-industry on every row (baseline section 7), so the derivation reads what production would have written.
--
-- Basis. Every position int_industry_corrected holds. Production's row is the one cmp_row_set has on both sides on the published basis
-- (side both, basis published), outside the quarters of cmp_excluded_quarter, joined to stg_holdings on accession and
-- cmp_row_set.production_context_id (else the context id), as cmp_name and cmp_class do. A position with no such row has status
-- not_compared and cause production_no_row (column not_compared names why: excluded_quarter, one_side, no_production_row): counted, not a
-- difference.
-- Values. Both sides trimmed, an empty text read as empty. Text fields: agree means the same characters; the key (macro page_heading_key,
-- the read's key: case, white space, "(continued)" and bracketed marks of up to three characters do not count) is compared as well, so a
-- difference in those only is a difference with cause continued_suffix, not an agreement. GICS fields: agree means the same name.
-- status  agree | differ | only_here (this layer has a value, production none) | only_production | both_empty | not_compared
--
-- Production's GICS path (column production_gics_path), as far as the build's data shows (baseline section 7, scripts/text/q_i0_21): the
-- label cache is not read by any model, so the label path is inferred, never reproduced. Over the fund's production rows (all quarters,
-- not underlying_schedule) with an industry text and a sub-industry, per text (trimmed, exact): the number of sub-industries and of issuers
-- (issuer_name as production holds it: numbered names such as "X 1" and "X 2" count as separate issuers). The first signal that holds sets
-- the path; production_gics_path_basis names the signal (fix round 1):
--   none     (basis no_sub_industry) production holds no sub-industry on the row.
--   label    (basis two_issuers) the row's text carries ONE sub-industry across two or more issuers in the fund: the label path sets one
--            value per text and production runs it after the company path, so it wins.
--   company  (basis several_sub_industries) the row's text carries more than one sub-industry in the fund: the label path, which gives every
--            row of a text one value, did not set this text.
--   company  (basis no_text) production holds no industry text, so its label path had nothing to map.
--   label    (basis gics_name) production's text has the key (page_heading_key) of production's own sub-industry, a GICS name of the seed:
--            production's label path maps an exact GICS name (baseline section 7).
--   label    (basis exact_draft_rule) the position's industry_filled has the key of production's text and maps through an industry_gics rule
--            drafted from the EXACT text (draft_source not ending _casefold) to production's sub-industry where the rule holds one, else to
--            production's sector and industry group. The rule was copied from production's label cache, so this signal is itself by
--            construction: it shows which path is consistent with the data, not which path production ran. A case-folded draft is never a
--            label signal (production's label path does not look the printed text up case-folded).
--   company  (basis company_value) production's sub-industry equals the company path's (int_industry_company_gics, exact key: reproduced).
--   cannot_tell  (basis none_holds) anything else.
--
-- cause: set on every differ, only_here and only_production row by TESTS on columns of the row (never a list of ids, no fund, no word test
-- on a text), and production_no_row on every not_compared row. Closed list, in this order; the first test that holds gives the cause;
-- tests_matched names every test that holds, so an overlap is visible. "Text fields" are industry_text and industry_filled; "text GICS
-- fields" are sector, industry_group and sub_industry.
--   continued_suffix          text fields: the two values differ but their keys are equal.
--   correction                text fields: the position has an industry correction (int_industry_corrected.correction_id) whose value has
--                             the same key as production's value, and this layer's value has another key or none. A rejected correction
--                             (correction_outcome rejected) explains nothing (Part 2 Task 3, notes item 8).
--   non_industry_section      text and text GICS fields: the read's status is not_industry (the heading at the fund's industry level is
--                             a section the fund's industry_heading rule names not an industry: commitments, joint venture, structured
--                             finance, cash), so this layer's industry_text is empty and industry_filled, if any, comes from the issuer.
--   production_value_not_a_fund_industry  text fields: the key of production's value is the key of no industry_text the fund prints (any
--                             position, any quarter): production holds a text that is not one of the fund's printed industries.
--   this_layer_no_heading     text and text GICS fields: the read's status is no_heading_at_level (the read keeps no heading at the
--                             fund's industry level for the position).
--   production_no_industry    text fields: this layer has a value and production's extracted_industry is empty.
--   this_layer_unmapped       text GICS fields: gics_status unmapped (industry_filled has no industry_gics rule in force).
--   rule_names_no_sub_industry  sub_industry: gics_status mapped, the rule holds no sub-industry (the text names an industry or group,
--                             not a sub-industry: task I5 keeps none) and production holds one.
--   production_no_sector      text GICS fields and company_sector: this layer has a value and production holds no sub-industry
--                             (production_gics_path none).
--   draft_from_casefold_cache_row  text GICS fields: production_gics_path label, this layer's industry_filled has the same key as
--                             production's text, and the rule's draft_source is a case-folded cache row (ends _casefold): the draft came
--                             from a cache row production's label path does not look up for this printed text (it looks up the exact
--                             text).
--   production_label_path     text GICS fields and company_sector: production_gics_path label (production's label path set a value for its
--                             text that differs from this layer's; on company_sector: production's label path overrode the company).
--   company_cache_other       company_sector: company_status not_gics (the company cache holds the warehouse's key with a value that is
--                             not a GICS sub-industry, such as Other).
--   production_company_path   text GICS fields: production_gics_path company (production took the sector from the company, not the text).
--                             company_sector: production_gics_path company with basis company_value or no_text (reproduced, or production
--                             has no text, so only its company path can have set the sector).
--   production_company_value_not_reproduced  company_sector: production_gics_path company and the warehouse's exact-key lookup of
--                             production's company cache is a hit with another value or has no entry (cause_detail hit_other_value or
--                             no_cache_entry): production's company value is not the one the warehouse reaches. Where a fund's production wrapper
--                             carries gics_industry_carry_back, its carry-back of later industries cannot be told from the company path.
--   not_yet_explained         anything else. Ceiling per fund, field and cause (dbt_project.yml var cmp_industry_max); every row listed
--                             in docs/i7_not_yet_explained.csv.
-- Null cause on agree and both_empty rows. Production is the comparison side only: nothing outside the comparison reads this model
-- (pytests/test_cmp_industry.py), and no value of production feeds anything else. Agreement with production is consistency, not
-- correctness; where the draft rule was copied from production's label cache (draft_source not _casefold), agreement on a text GICS field
-- is by construction.
with base as (
    select
        k.accession
        , k.context_id
        , k.cik
        , k.report_date
        , nullif(trim(k.industry_text), '') as industry_text
        , nullif(trim(k.industry_filled), '') as industry_filled
        , k.status as read_status
        , k.not_industry_kind
        , k.correction_id
        , nullif(trim(k.correction_value), '') as correction_value
        , k.correction_outcome
        , r.industry_fill_source
    from {{ ref('int_industry_corrected') }} k
    join {{ ref('int_industry_read') }} r on r.accession = k.accession and r.context_id = k.context_id
)

, compared as (
    select c.accession, c.context_id, coalesce(c.production_context_id, c.context_id) as production_context_id
    from {{ ref('cmp_row_set') }} c
    where c.side = 'both'
      and c.basis = 'published'
      and not exists (
          select 1 from {{ ref('cmp_excluded_quarter') }} x where x.cik = c.cik and x.report_date = c.report_date
      )
)

, row_set as (
    select accession, context_id, bool_or(side = 'both') as on_both_sides
    from {{ ref('cmp_row_set') }}
    where basis = 'published'
    group by 1, 2
)

, prod_all as (
    select
        cik
        , accession_number as accession
        , src_context_id as context_id
        , issuer_name
        , nullif(trim(extracted_industry), '') as industry
        , nullif(trim(gics_sector), '') as gics_sector
        , nullif(trim(gics_sub_industry), '') as gics_sub_industry
        , accounting_record_class
    from {{ ref('stg_holdings') }}
)

, prod_text as (
    -- per fund and production text: sub-industries and issuers over the fund's production rows with a sub-industry
    select cik, industry, count(distinct gics_sub_industry) as text_sub_industries, count(distinct issuer_name) as text_issuers
    from prod_all
    where industry is not null and gics_sub_industry is not null and accounting_record_class is distinct from 'underlying_schedule'
    group by 1, 2
)

, fund_industry as (
    -- the keys of every industry_text the fund prints (any position, any quarter)
    select distinct cik, {{ page_heading_key('industry_text') }} as industry_key
    from {{ ref('int_industry_corrected') }}
    where industry_text is not null
)

, joined as (
    select
        b.*
        , p.accession is not null as in_production
        , case
            when p.accession is not null then null
            when exists (select 1 from {{ ref('cmp_excluded_quarter') }} x where x.cik = b.cik and x.report_date = b.report_date)
              then 'excluded_quarter'
            when coalesce(rs.on_both_sides, false) then 'no_production_row'
            else 'one_side'
          end as not_compared
        , p.industry as production_industry
        , p.gics_sector as production_sector
        , ph.industry_group as production_industry_group
        , p.gics_sub_industry as production_sub_industry
        , pt.text_sub_industries as production_text_sub_industries
        , pt.text_issuers as production_text_issuers
        , g.gics_status
        , g.rule_id as gics_rule_id
        , g.draft_source
        , g.text_gics_sector
        , g.text_gics_industry_group
        , g.text_gics_sub_industry
        , co.company_status
        , co.company_gics_source
        , co.company_gics_sector
        , co.company_gics_sub_industry
        , case
            when p.accession is null then null
            when p.gics_sub_industry is null then 'no_sub_industry'
            when pt.text_sub_industries = 1 and pt.text_issuers >= 2 then 'two_issuers'
            when pt.text_sub_industries > 1 then 'several_sub_industries'
            when p.industry is null then 'no_text'
            when {{ page_heading_key('p.industry') }} = {{ page_heading_key('p.gics_sub_industry') }} and ph.sub_industry is not null
              then 'gics_name'
            when g.gics_status = 'mapped' and g.draft_source not like '%\_casefold' escape '\' and g.draft_source not in ('gics_name', 'owner_accepted')
                 and {{ page_heading_key('b.industry_filled') }} = {{ page_heading_key('p.industry') }}
                 and ((g.text_gics_sub_industry is not null and g.text_gics_sub_industry = p.gics_sub_industry)
                      or (g.text_gics_sub_industry is null and g.text_gics_sector = p.gics_sector
                          and g.text_gics_industry_group = ph.industry_group))
              then 'exact_draft_rule'
            when p.gics_sub_industry = co.company_gics_sub_industry then 'company_value'
            else 'none_holds'
          end as production_gics_path_basis
        , p.industry is not null
          and not exists (select 1 from fund_industry f where f.cik = b.cik and f.industry_key = {{ page_heading_key('p.industry') }})
            as production_value_not_a_fund_industry
    from base b
    left join compared c on c.accession = b.accession and c.context_id = b.context_id
    left join prod_all p on p.accession = b.accession and p.context_id = c.production_context_id
    left join row_set rs on rs.accession = b.accession and rs.context_id = b.context_id
    left join prod_text pt on pt.cik = b.cik and pt.industry = p.industry
    left join {{ ref('gics_hierarchy') }} ph on ph.sub_industry = p.gics_sub_industry
    left join {{ ref('int_industry_gics') }} g on g.accession = b.accession and g.context_id = b.context_id
    left join {{ ref('int_industry_company_gics') }} co on co.accession = b.accession and co.context_id = b.context_id
)

, rows_ as (
    select
        j.*
        , case
            when j.production_gics_path_basis = 'no_sub_industry' then 'none'
            when j.production_gics_path_basis in ('two_issuers', 'gics_name', 'exact_draft_rule') then 'label'
            when j.production_gics_path_basis in ('several_sub_industries', 'no_text', 'company_value') then 'company'
            when j.production_gics_path_basis = 'none_holds' then 'cannot_tell'
          end as production_gics_path
        , f.field
        , f.field in ('industry_text', 'industry_filled') as is_text_field
        , f.field in ('sector', 'industry_group', 'sub_industry') as is_text_gics_field
        , case f.field
            when 'industry_text' then j.industry_text
            when 'industry_filled' then j.industry_filled
            when 'sector' then j.text_gics_sector
            when 'industry_group' then j.text_gics_industry_group
            when 'sub_industry' then j.text_gics_sub_industry
            when 'company_sector' then j.company_gics_sector
          end as value_here
        , case f.field
            when 'industry_text' then j.production_industry
            when 'industry_filled' then j.production_industry
            when 'sector' then j.production_sector
            when 'industry_group' then j.production_industry_group
            when 'sub_industry' then j.production_sub_industry
            when 'company_sector' then j.production_sector
          end as value_production
    from joined j
    cross join (values ('industry_text'), ('industry_filled'), ('sector'), ('industry_group'), ('sub_industry'), ('company_sector')) f(field)
)

, parts as (
    select
        r.*
        , case
            when not in_production then 'not_compared'
            when value_here is null and value_production is null then 'both_empty'
            when value_production is null then 'only_here'
            when value_here is null then 'only_production'
            when value_here = value_production then 'agree'
            else 'differ'
          end as status
        , case when is_text_field and value_here is not null then {{ page_heading_key('value_here') }} end as key_here
        , case when is_text_field and value_production is not null then {{ page_heading_key('value_production') }} end as key_production
        , case when industry_filled is not null then {{ page_heading_key('industry_filled') }} end as filled_key
        , case when production_industry is not null then {{ page_heading_key('production_industry') }} end as production_industry_key
        , case when correction_value is not null then {{ page_heading_key('correction_value') }} end as correction_key
    from rows_ r
)

, tests as (
    select
        p.*
        , coalesce(is_text_field and status = 'differ' and key_here = key_production, false) as t_continued_suffix
        , coalesce(is_text_field and status in ('differ', 'only_production') and correction_id is not null and correction_outcome is distinct from 'rejected'
                   and correction_key = key_production and key_here is distinct from key_production, false) as t_correction
        , coalesce((is_text_field or is_text_gics_field) and read_status = 'not_industry', false) as t_non_industry_section
        , coalesce(is_text_field and status in ('differ', 'only_production') and production_value_not_a_fund_industry, false)
            as t_production_value_not_a_fund_industry
        , coalesce((is_text_field or is_text_gics_field) and read_status = 'no_heading_at_level', false) as t_this_layer_no_heading
        , coalesce(is_text_field and status = 'only_here', false) as t_production_no_industry
        , coalesce(is_text_gics_field and gics_status = 'unmapped', false) as t_this_layer_unmapped
        , coalesce(field = 'sub_industry' and gics_status = 'mapped' and text_gics_sub_industry is null and value_production is not null, false)
            as t_rule_names_no_sub_industry
        , coalesce((is_text_gics_field or field = 'company_sector') and status = 'only_here' and production_gics_path = 'none', false)
            as t_production_no_sector
        , coalesce(is_text_gics_field and production_gics_path = 'label' and filled_key = production_industry_key
                   and draft_source like '%\_casefold' escape '\', false) as t_draft_from_casefold
        , coalesce((is_text_gics_field or field = 'company_sector') and production_gics_path = 'label', false) as t_production_label_path
        , coalesce(field = 'company_sector' and company_status = 'not_gics', false) as t_company_cache_other
        , coalesce(production_gics_path = 'company'
                   and (is_text_gics_field
                        or (field = 'company_sector' and production_gics_path_basis in ('company_value', 'no_text'))), false)
            as t_production_company_path
        , coalesce(field = 'company_sector' and production_gics_path = 'company' and company_status in ('hit', 'no_cache_entry'), false)
            as t_company_value_not_reproduced
    from parts p
)

, caused as (
    select
        t.*
        , case
            when status = 'not_compared' then 'production_no_row'
            when status not in ('differ', 'only_here', 'only_production') then null
            when t_continued_suffix then 'continued_suffix'
            when t_correction then 'correction'
            when t_non_industry_section then 'non_industry_section'
            when t_production_value_not_a_fund_industry then 'production_value_not_a_fund_industry'
            when t_this_layer_no_heading then 'this_layer_no_heading'
            when t_production_no_industry then 'production_no_industry'
            when t_this_layer_unmapped then 'this_layer_unmapped'
            when t_rule_names_no_sub_industry then 'rule_names_no_sub_industry'
            when t_production_no_sector then 'production_no_sector'
            when t_draft_from_casefold then 'draft_from_casefold_cache_row'
            when t_production_label_path then 'production_label_path'
            when t_company_cache_other then 'company_cache_other'
            when t_production_company_path then 'production_company_path'
            when t_company_value_not_reproduced then 'production_company_value_not_reproduced'
            else 'not_yet_explained'
          end as cause
        , case when status in ('differ', 'only_here', 'only_production') then array_to_string(list_filter([
            case when t_continued_suffix then 'continued_suffix' end
            , case when t_correction then 'correction' end
            , case when t_non_industry_section then 'non_industry_section' end
            , case when t_production_value_not_a_fund_industry then 'production_value_not_a_fund_industry' end
            , case when t_this_layer_no_heading then 'this_layer_no_heading' end
            , case when t_production_no_industry then 'production_no_industry' end
            , case when t_this_layer_unmapped then 'this_layer_unmapped' end
            , case when t_rule_names_no_sub_industry then 'rule_names_no_sub_industry' end
            , case when t_production_no_sector then 'production_no_sector' end
            , case when t_draft_from_casefold then 'draft_from_casefold_cache_row' end
            , case when t_production_label_path then 'production_label_path' end
            , case when t_company_cache_other then 'company_cache_other' end
            , case when t_production_company_path then 'production_company_path' end
            , case when t_company_value_not_reproduced then 'production_company_value_not_reproduced' end
          ], x -> x is not null), ',') end as tests_matched
    from tests t
)

, detailed as (
    select
        c.*
        , case when cause = 'production_company_value_not_reproduced' then
            case company_status when 'hit' then 'hit_other_value' else 'no_cache_entry' end
          end as cause_detail
    from caused c
)

select
    accession
    , context_id
    , field
    , cik
    , report_date
    , value_here
    , value_production
    , status
    , cause
    , cause_detail
    , tests_matched
    , not_compared
    , key_here
    , key_production
    , read_status
    , not_industry_kind
    , industry_fill_source
    , correction_id
    , correction_value
    , gics_status
    , gics_rule_id
    , draft_source
    , company_status
    , company_gics_source
    , production_industry
    , production_sub_industry
    , production_gics_path
    , production_gics_path_basis
    , production_text_sub_industries
    , production_text_issuers
    , production_value_not_a_fund_industry
from detailed
