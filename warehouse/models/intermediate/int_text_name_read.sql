-- Text slice L task L5 (2026-11-27): the issuer and the instrument of each position, one value per part from the two
-- sources. The printed page LEADS, the label is the check (owner 2026-11-27). Nothing here is published outside the
-- warehouse: no spine, staging, cmp or mart model reads it (pytest test_text_models_no_production.py).
-- One row per (accession, context_id, part, level) for every context of int_label and every published position of
-- int_page_name_cell. Parts: issuer and instrument_text (two sources) and the label-only parts heading_text (level 0 or
-- 1), rate_text, maturity_text, affiliation_marker, row_number, marker (source label, carried through).
-- From int_page_name_cell only issuer_text, instrument_text, rule_id, grade and (macro name_two_source) the held cell_instrument_tail are
-- read (controller ruling 18: nothing that encodes how the page cut depends on the label), so every row, cut or not, is compared like any
-- other (N4, N5). The page cut reads the cell alone, so a `checked` value does not depend on the label's cut
-- (pytest test_page_name_cell_does_not_read_the_label, query q_l5f_checked_independent.sql).
-- Columns:
--   value        the published value: the page's where the page has one, else the label's. Trailing footnote marks removed (macro
--                name_mark_pattern: one definition, both sides) and white space made one space (macro name_norm), nothing else. A label read as a
--                whole (unparsed) is taken without its row number, affiliation text and marker (its core).
--   source       page | label.
--   rule_id      the rule that gave the value: the label_source rule (page) or the label_split rule or the label pattern (label).
--   grade        checked      the page value, and the label's part is equal to it (macro name_difference = agree), and the page rule
--                             is not graded matches_few_rows or owner (those two grades are kept: a rule accepted on under 5 rows is
--                             still matches_few_rows, an owner-accepted rule is still owner).
--                untested     the page value where the label has no such part, or where the label differs (the page value is still
--                             published, the label value is held in int_text_name_held); and every label value (source label).
--                For the label-only parts: the part's own grade.
--   status       agree | differ | page_only | label_only | not_compared  (page_only: the label has no such part).
--                not_compared (L11 fix round 1, controller ruling 38): the page has a value and the label's value is the whole-label
--                fallback (int_label_outcome unparsed: no rule read the label, so its value is the whole core). Comparing a printed issuer
--                with an uncut label says only "label not parsed", which the unparsed listing already counts (int_text_name_unit_member,
--                ceilings per fund and reason). Not a disagreement: no held row, no finding; the page value is published, graded untested;
--                the label value stays in other_value. A label read by a rule (split or issuer_only) that differs is still differ.
--   difference_kind  where status is differ: case_only, punctuation_only, label_longer, page_longer, different (null on not_compared).
--   bracket_moved  (L11 A1) true where the published value is not a verbatim slice of its source text: the cut moved a closing bracket from the
--                tail back to the issuer ("A (B - Class A Units)" is issuer "A (B)"). The page's flag where the value is the page's, else the label's.
--                Issuer rows only (L11 fix round 1, review M1): the instrument of such a cut is a verbatim slice, so its row is false.
--   other_value, other_rule_id  the other source's value (normalised) and rule; null where it has none.
--   is_published the context is a published position.
-- Controller ruling 19 (owner Q8): where the page rule that read the position has NO instrument column, the instrument comes only from the
-- cell (the text after the separator). The label's instrument is then never published: it is not a row here; int_text_name_withheld holds
-- it beside the field, with the cell's held tail. A position that no page rule read (no rule) keeps the label fallback.
-- No pass mark: the share that agrees is reported (int_text_name_agreement), not gated.
-- Agreement with the page or the label is consistency, not correctness: both are typed by the same filer and no page
-- was read by a person.
with src as (
    {{ name_two_source() }}
)

, lpart as (
    {{ name_label_parts() }}
)

, unparsed as (
    -- ruling 38: labels no rule read (their value is the whole-label fallback)
    select accession, context_id from {{ ref('int_label_outcome') }} where outcome = 'unparsed'
)

, compared as (
    select
        t.*
        , case when t.page_value is not null and t.label_value is not null and u.accession is not null then 'not_compared'
               when t.page_value is not null and t.label_value is not null
               then {{ name_difference('t.page_value', 't.label_value') }} end as comparison
    from src t
    left join unparsed u on u.accession = t.accession and u.context_id = t.context_id
    where (page_value is not null or label_value is not null)
      and not (part = 'instrument_text' and page_value is null and page_rule_no_instrument)
)

, two_out as (
    select
        accession, context_id, part, null::integer as level
        , coalesce(page_value, label_value) as value
        , case when page_value is not null then 'page' else 'label' end as source
        , case when page_value is not null then page_rule_id else label_rule_id end as rule_id
        , case
            when page_value is null then 'untested'
            when comparison = 'agree' then case when page_grade in ('matches_few_rows', 'owner') then page_grade else 'checked' end
            else 'untested'
          end as grade
        , case when page_value is null then 'label_only'
               when label_value is null then 'page_only'
               when comparison = 'agree' then 'agree'
               when comparison = 'not_compared' then 'not_compared'
               else 'differ' end as status
        , case when comparison not in ('agree', 'not_compared') then comparison end as difference_kind
        , case when page_value is not null then label_value else page_value end as other_value
        , case when page_value is not null then label_rule_id else page_rule_id end as other_rule_id
        -- L11 fix round 1 (review M1): only an issuer can carry a moved bracket; an instrument is a verbatim slice of its text
        , part = 'issuer' and case when page_value is not null then page_bracket_moved else label_bracket_moved end as bracket_moved
        , cik, report_date, is_published
    from compared
)

, label_only as (
    select accession, context_id, part, level, text as value, 'label' as source, rule_id, grade
        , 'label_only' as status, null::varchar as difference_kind, null::varchar as other_value, null::varchar as other_rule_id
        , false as bracket_moved
        , cik, report_date, is_published
    from lpart
    where part not in ('issuer', 'instrument_text') and text is not null
)

select * from two_out
union all
select * from label_only
