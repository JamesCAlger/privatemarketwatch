-- Totals slice T4 (2026-11-30): the printed total rows the heading model reads, before corrections. One row per printed
-- row (accession, row_index). Decides no role and changes no amount.
--
-- The rows are int_page_total_row's rows of status aggregate, computed by the same macro (page_total_row_core) but
-- upstream of the corrected page cell: int_name_corrected_page_cell reads the headings, so this model cannot exclude
-- the rows it places. Test int_page_heading_total_matches_total_row lists the difference (rows a correction makes a
-- position's row; they stay here and are counted).
-- Kept: one fair-value context on the row (contexts 1) and that context's role is aggregate (int_source_row).
-- label_key   macro page_total_label_key of the printed label (a leading total or subtotal and a trailing total
--             removed, then page_heading_key); '' when there is no label.
-- kinds, members, agg_level from int_aggregate (null kinds and members for the label and sum aggregates of rules 4 to 6).
-- innermost_kind  the innermost of the aggregate's kinds in the fixed order issuer, industry, class, affiliation (a
--             block of one issuer within one industry is closed at the issuer); 'none' for the fund total (kinds
--             [none]); null for rules 4 to 6.
-- closes_all  the aggregate totals the whole schedule: kinds [none], or int_aggregate level total (a "total investments"
--             label).
-- member_key  the local name of the aggregate's member on its innermost kind, a trailing 'Member' dropped, lower case,
--             letters and digits only (null where there is none).
with core as (
    {{ page_total_row_core() }}
)

, joined as (
    select
        c.*
        , a.level as agg_level
        , a.kinds
        , a.members
        , case
            when a.kinds is null then null
            when list_contains(a.kinds, 'issuer') then 'issuer'
            when list_contains(a.kinds, 'industry') then 'industry'
            when list_contains(a.kinds, 'class') then 'class'
            when list_contains(a.kinds, 'affiliation') then 'affiliation'
            when a.kinds = ['none'] then 'none'
          end as innermost_kind
    from core c
    join {{ ref('int_source_row') }} sr
        on sr.accession = c.accession and sr.context_id = c.context_id and sr.role = 'aggregate'
    left join {{ ref('int_aggregate') }} a on a.accession = c.accession and a.context_id = c.context_id
    where c.contexts = 1
)

select
    accession
    , cik
    , report_date
    , schedule_seq
    , table_index
    , row_index
    , context_id
    , printed_label
    , label_kind
    , case when printed_label is null then '' else {{ page_total_label_key('printed_label') }} end as label_key
    , agg_level
    , kinds
    , members
    , innermost_kind
    , coalesce(kinds = ['none'], false) or coalesce(agg_level = 'total', false) as closes_all
    , case when innermost_kind in ('issuer', 'industry', 'class', 'affiliation') then
        nullif(regexp_replace(lower(regexp_replace(
            split_part(list_filter(members, m -> starts_with(m, innermost_kind || '='))[1], '=', 2), 'Member$', '')),
            '[^a-z0-9]', '', 'g'), '')
      end as member_key
from joined
