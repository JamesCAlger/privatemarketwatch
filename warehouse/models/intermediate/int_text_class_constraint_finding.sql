-- Text slice C task C8 (2026-11-29): one finding per (fund, constraint, category rule) over the failed rows of int_text_class_constraint.
-- One row per finding_id. The category rule is the rule that gave the position its category (the same rule key as the class findings of
-- int_text_class_finding: a hash of the rule's fund, source, text key, dates and mapped values; 'role' for the cash flag; 'none' for no
-- category). The id is the first 16 hex characters of md5(cik | constraint_name | category_rule_key), the way the class findings build
-- theirs; it does not change the ids of those findings. No count, date, filing, position or row order enters the id
-- (tests/int_text_class_constraint_finding_ids.sql recomputes it).
-- Columns: categories (the categories of the group), reasons (the failing reasons), positions, first/last_report_date, example_keys (three
-- smallest accession|context_id), example (the smallest key's category, facts on the row and reason), category_rule_id (one rule id of the
-- key), category_text (that rule's printed text), note.
with failed as (
    select f.*, f.accession || '|' || f.context_id as pos_key
    from {{ ref('int_text_class_constraint') }} f
    where f.result = 'fail'
)

, rule as (
    select rule_id, text_printed, source from {{ ref('int_class_text_rule') }}
)

, grouped as (
    select
        left(md5(cik || '|' || constraint_name || '|' || category_rule_key), 16) as finding_id
        , cik
        , constraint_name
        , any_value(constraint_in_words) as constraint_in_words
        , category_rule_key
        , list(distinct category order by category) as categories
        , list(distinct reason order by reason) as reasons
        , count(distinct pos_key) as positions
        , min(report_date) as first_report_date
        , max(report_date) as last_report_date
        , array_slice(list(distinct pos_key order by pos_key), 1, 3) as example_keys
        , min_by('category=' || category || ' on the row: ' || coalesce(facts_present, '') || ' reason=' || coalesce(reason, ''), pos_key)
            as example
        , min(category_rule_id) as category_rule_id
    from failed
    group by cik, constraint_name, category_rule_key
)

select g.*
    , r.source || ': ' || r.text_printed as category_text
    , 'Flag. A numbers-against-class constraint failed on the read class. Nothing is changed; a person decides whether the class or the numbers are wrong.' as note
from grouped g
left join rule r on r.rule_id = g.category_rule_id
