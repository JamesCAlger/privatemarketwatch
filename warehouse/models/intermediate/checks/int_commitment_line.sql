-- Owner ruling 2026-12-16: commitment lines are positions, and a commitment line is not a debt row that lacks its terms.
-- One row per position the PAGE marks as a commitment line: a heading printed above the position's row
-- (int_position_heading, any level) holds the text of var commitment_heading_pattern ("commitment", so also "commitments").
-- Read by the two "debt carries debt terms" checks (K1 in int_text_class_constraint, N6 in int_text_name_constraint),
-- which pass such a row when its fair value is not above zero. Nothing here changes a value, a class or what is
-- published.
--
-- Page layer only, on purpose: the text checks may not read anything after corrections or production
-- (pytests/test_text_models_no_production.py). Two kinds of evidence, both read from the page:
--   heading       a heading printed above the position's row holds the commitment word (the nearest level that matches)
--   undrawn_note  the position's own row prints the marker of a footnote that says nothing was drawn (int_undrawn_note_line,
--                 footnote statuses slice 2026-12-17); evidence is the id of the footnote rule
-- One row per position; a position with both kinds is listed once, as heading. The footnote status unfunded of
-- int_position_status is NOT read: it is linked on positions after corrections. A fund that marks its commitment lines by
-- footnote only is covered where its footnote has the status undrawn.
--
-- NOT evidence: a fair value at or below zero on its own. A written-off loan has the same fair value (ruling 29a of
-- slice L); such a row with no terms and no commitments heading still fails.
--
-- evidence: the heading text matched, or the footnote rule id. evidence_kind: heading, undrawn_note.
with heading as (
    select accession, context_id, arg_min(text, heading_rank) as evidence
    from {{ ref('int_position_heading') }}
    where regexp_matches(lower(text), '{{ var("commitment_heading_pattern") }}')
    group by accession, context_id
)

select accession, context_id, evidence, 'heading' as evidence_kind from heading
union all
select n.accession, n.context_id, n.rule_id, 'undrawn_note'
from {{ ref('int_undrawn_note_line') }} n
anti join heading h on h.accession = n.accession and h.context_id = n.context_id
