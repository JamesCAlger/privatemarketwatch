-- Text slice I task I2 (2026-12-07): one finding per (fund, constraint, rule pair) over the held industry values of
-- int_industry_held. One row per finding_id. A held row is in exactly one finding (tests/int_industry_held_finding_complete.sql).
--
-- finding_id: the first 16 hex characters of md5(cik | constraint_name | against_rule_key | held_rule_key), built the way
-- int_text_class_finding builds its id. against_rule_key: the industry_heading rule's key, md5 of fund, heading level and dates
-- (what the rule reads; not its id, evidence, note or not_industry list). held_rule_key: for a label the label_split rule's key
-- (macro name_label_rule_key, as int_text_name_finding), 'corrected_page' for the corrected page read, and (task I3) for the
-- industry block constraints 'block:' and the held block_name (the block's member as filed, or its label key). No count, date, filing,
-- position or row order enters the id (tests/int_industry_finding_ids_stable.sql recomputes it).
-- Columns: positions, held_rows, first/last_report_date, example_keys (three smallest accession|context_id), example (the
-- smallest key's published and held values), against_rule_id, held_rule_id (one rule id of each key), note.
with held as (
    select h.*, h.accession || '|' || h.context_id as pos_key
    from {{ ref('int_industry_held') }} h
)

, heading_rule_key as (
    select rule_id
        , left(md5(concat_ws('|', cik, cast(heading_level as varchar), coalesce(cast(valid_from as varchar), '')
            , coalesce(cast(valid_to as varchar), ''))), 16) as rule_key
    -- task I3 (I2 review): concat_ws drops a null field and shifts the others, so every date is coalesced to ''
    from {{ ref('int_industry_heading_rule') }}
)

, label_key as (
    {{ name_label_rule_key() }}
)

, keyed as (
    select h.*
        , coalesce(hk.rule_key, 'none') as against_rule_key
        , case
            when h.held_source = 'corrected_page' then 'corrected_page'
            when h.block_name is not null then 'block:' || h.block_name
            when h.held_rule_id is null then 'none'
            else coalesce(lk.rule_key, h.held_rule_id)
          end as held_rule_key
    from held h
    left join heading_rule_key hk on hk.rule_id = h.rule_id
    left join label_key lk on lk.rule_id = h.held_rule_id
)

select
    left(md5(cik || '|' || constraint_name || '|' || against_rule_key || '|' || held_rule_key), 16) as finding_id
    , cik
    , constraint_name
    , against_rule_key
    , held_rule_key
    , min(rule_id) as against_rule_id
    , min(held_rule_id) as held_rule_id
    , count(distinct pos_key) as positions
    , count(*) as held_rows
    , min(report_date) as first_report_date
    , max(report_date) as last_report_date
    , array_slice(list(distinct pos_key order by pos_key), 1, 3) as example_keys
    , min_by('published=' || coalesce(value, '(none)') || ' held=' || coalesce(held_value, '(none)'), pos_key) as example
    , case constraint_name
        when 'label_differs_from_heading' then 'Flag. The label heading part at the industry level differs from the printed heading above the row. The heading stands; the label is held. The label is cut at the printed headings, so this is not an independent check.'
        when 'corrected_page_differs_from_page' then 'Flag. The heading above the row a correction placed the position on differs from the heading above its printed row. The page read stands; the other is held.'
        when 'tied_block_names_another_industry' then 'Flag. The rows under the heading sum to the filer''s industry subtotal, but neither the subtotal''s label nor its tagged member names the heading''s industry (by string or an industry_member rule). The heading stands; the member or label is held. The member may name a company, another industry, or the same industry by a word no rule reads.'
        when 'tied_block_holds_several_industries' then 'Flag. The rows that sum to one filer''s industry subtotal sit under two or more printed industries. Each row keeps its own heading; the block''s industries are held.'
      end as note
from keyed
group by cik, constraint_name, against_rule_key, held_rule_key
