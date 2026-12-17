-- Text slice C task C8 (2026-11-29): constraints K1 to K12 between the class of a position and the numbers on its row. FLAGS ONLY: nothing
-- here changes a value, drops a row or blocks a build. One row per published position (read side) and constraint of seed class_constraint
-- (the table of constraints is data; macro class_constraint_eval evaluates it). result: pass, fail, not_applicable.
-- Reads the class READ (int_text_class_read, positions published before corrections), not the corrected side
-- (pytests/test_text_models_no_production.py). Facts on the row: macro name_row_facts, the same definition as N6 and N7.
-- Columns: category, category_source (heading, cell, role, label), category_rule_id, category_rule_key (the rule that gave the category;
-- 'role' for the cash flag, 'none' where no category), family (seed class_category.family), lien, facts_present, constraint_name,
-- constraint_in_words, kind (require, forbid, info), result, reason, fair_value_not_positive.
-- A constraint is as good as the class read: a consistent wrong class passes. Zero facts and a fair value at or below zero are consistent
-- with an unfunded commitment line, not proven. Agreement is consistency, not correctness. No page was read by a person.
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date
        , r.value as category, r.source as category_source, r.rule_id as category_rule_id
        , case when r.value is null then 'none' else coalesce(r.rule_key, r.label_rule_key, 'none') end as category_rule_key
        , c.family
        , l.value as lien
    from {{ ref('int_text_class_read') }} r
    left join {{ ref('class_category') }} c on c.value = r.value
    left join {{ ref('int_text_class_read') }} l
        on l.accession = r.accession and l.context_id = r.context_id and l.field = 'lien'
    where r.field = 'category' and r.is_published
)

, base as (
    select p.*, f.has_principal, f.has_principal_nonzero, f.has_rate, f.has_spread, f.has_reference_rate, f.has_shares, f.has_nonzero_fact, f.fair_value_not_positive
    from pos p
    join ({{ name_row_facts('pos') }}) f on f.accession = p.accession and f.context_id = p.context_id
)

-- Owner ruling 2026-12-16 (commitment lines are positions): a 'require' constraint that fails (K1, debt carries debt
-- terms) on a row whose fair value is not above zero PASSES with reason commitment_line when the filing marks the row
-- as a commitment line (int_commitment_line: a commitments heading printed above the row; page layer only). The
-- same failing row without that mark still fails: a fair value at or below zero alone is not evidence (ruling 29a).
select e.* replace (
        case when {{ commitment_line_passes('e.kind = \'require\'', 'e.result', 'e.fair_value_not_positive', 'c.accession') }}
             then 'pass' else e.result end as result
        , case when {{ commitment_line_passes('e.kind = \'require\'', 'e.result', 'e.fair_value_not_positive', 'c.accession') }}
               then 'commitment_line' else e.reason end as reason
    )
from (
{{ class_constraint_eval('base') }}
) e
left join {{ ref('int_commitment_line') }} c on c.accession = e.accession and c.context_id = e.context_id
