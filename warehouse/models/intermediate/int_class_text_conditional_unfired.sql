-- Text slice C task C3 fix round 1 (item 5): published positions whose instrument text has ONLY conditional class_text rules in
-- force and none of them fires under the categories the headings above the position give. Such a text counts as mapped in
-- int_class_text_coverage (outside every condition it states nothing, by the rule's decision), so this listing shows where that
-- decision is used. One row per position. A listing, not a read: the heading categories are every category a class_text heading
-- rule in force gives to a heading text above the position (any level; two headings that differ are not resolved here, task C4
-- does that). Macros class_text_key_instrument, class_text_key_heading, class_text_rule_in_force; a conditional rule fires when its
-- under_category shares a category with the headings (macro class_text_rule_fires, the same test per category).
-- Test class_text_conditional_unfired (warn above 0; measured 0 on 2026-11-29: every bare class letter and CLO equity text sits
-- under a structured heading).
with pos as (
    select cik, accession, context_id, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, rule as (
    select * from {{ ref('int_class_text_rule') }}
)

, instrument as (
    select p.*, {{ class_text_key_instrument('n.value') }} as text_key
    from pos p
    join {{ ref('int_name_corrected') }} n on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'instrument_text' and n.is_published and n.value is not null and trim(n.value) <> ''
)

, conditional_only as (
    select i.cik, i.accession, i.context_id, i.report_date, i.text_key
        , list_distinct(flatten(list(r.under_category))) as condition_categories
    from instrument i
    join rule r
        on r.cik = i.cik and r.source = 'instrument_text' and r.text_key = i.text_key
        and {{ class_text_rule_in_force('r', 'i.report_date') }}
    group by all
    having count(*) filter (where r.under_category is null) = 0
)

, heading_category as (
    select c.accession, c.context_id, list_distinct(list(r.category)) as heading_categories
    from conditional_only c
    join {{ ref('int_position_heading') }} h on h.accession = c.accession and h.context_id = c.context_id
    join rule r
        on r.cik = c.cik and r.source = 'heading' and r.text_key = {{ class_text_key_heading('h.text') }}
        and r.category is not null and {{ class_text_rule_in_force('r', 'c.report_date') }}
    group by all
)

select c.cik, c.accession, c.context_id, c.report_date, c.text_key, c.condition_categories
    , coalesce(hc.heading_categories, []::varchar[]) as heading_categories
from conditional_only c
left join heading_category hc on hc.accession = c.accession and hc.context_id = c.context_id
where len(list_intersect(c.condition_categories, coalesce(hc.heading_categories, []::varchar[]))) = 0
