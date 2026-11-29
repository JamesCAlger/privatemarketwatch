-- Text slice C task C4 (2026-11-29): one finding per (fund, constraint, rule pair) over the held class values of int_text_class_held.
-- One row per finding_id. A held row is in exactly one finding (tests/int_text_class_held_finding_complete.sql).
--
-- finding_id: the first 16 hex characters of md5(cik | constraint_name | against_rule_key | held_rule_key), built the way
-- int_text_name_finding builds its id. A rule key is md5 of the rule's fund, source, text key and dates (macro class_text_sources): what
-- the rule reads, not its evidence, note or id; 'role' is the cash flag and 'none' a missing category. No count, date, filing, position or
-- row order enters the id (tests/int_text_class_finding_ids_stable.sql recomputes it; the CI fixture compares the ids of two builds).
-- Columns: fields (the fields the group holds), positions, held_rows, first/last_report_date, example_keys (three smallest
-- accession|context_id), example (the smallest key's field, published value and held value), against_rule_id / held_rule_id (one rule id
-- of each key), the texts of those rules, note (what the constraint means).
with held as (
    select h.*, h.accession || '|' || h.context_id as pos_key
    from {{ ref('int_text_class_held') }} h
)

, rule as (
    select rule_id, text_printed, source from {{ ref('int_class_text_rule') }}
)

, grouped as (
    select
        left(md5(cik || '|' || constraint_name || '|' || against_rule_key || '|' || held_rule_key), 16) as finding_id
        , cik
        , constraint_name
        , against_rule_key
        , held_rule_key
        , list(distinct field order by field) as fields
        , count(distinct pos_key) as positions
        , count(*) as held_rows
        , min(report_date) as first_report_date
        , max(report_date) as last_report_date
        , array_slice(list(distinct pos_key order by pos_key), 1, 3) as example_keys
        , min_by(field || ': published=' || coalesce(value, '(none)') || ' held=' || held_value, pos_key || field || held_value)
            as example
        , min(case when constraint_name = 'lien_without_debt' then null else rule_id end) as against_rule_id
        , min(held_rule_id) as held_rule_id
    from held
    group by cik, constraint_name, against_rule_key, held_rule_key
)

select g.*
    , ra.source || ': ' || ra.text_printed as against_text
    , rh.source || ': ' || rh.text_printed as held_text
    , case g.constraint_name
        when 'cell_differs_from_heading' then 'Flag. Heading and cell state different values outside one family. Category and lien: the heading is published, the cell held (owner answer 1). Type: the cell is published, the heading held.'
        when 'heading_conflict' then 'Flag. Two class headings above the position state different values for one field, neither the parent of the other. The nearest leads; the farther is held.'
        when 'lien_without_debt' then 'Flag. A lien stated where the published category takes none (or there is no category). No lien is published; the lien is held.'
        when 'label_differs' then 'Flag. The label instrument part states a value that differs from the published page value (a parent or child is not a difference). The page value stands.'
        when 'superseded_section_heading' then 'Page layout, not a disagreement: the heading model keeps an earlier class section above the section that replaced it (slice P limit). The superseded heading gives no field; no owner decision is needed.'
        when 'label_contradicts_page' then 'Flag. No page source states the field and the label does, but the label contradicts the page on category, so its value is not published (ruling 16 guard).'
        when 'cash_text_differs' then 'Flag. A cash row whose text gives a category other than cash. The text category is published; the role cash is held.'
      end as note
from grouped g
left join rule ra on ra.rule_id = g.against_rule_id
left join rule rh on rh.rule_id = g.held_rule_id
