-- Text slice L task L5 (2026-11-27): the issuer and the instrument of each position, one value per part from the two
-- sources. The printed page LEADS, the label is the check (owner 2026-11-27). Nothing here is published outside the
-- warehouse: no spine, staging, cmp or mart model reads it (pytest test_text_models_no_production.py).
-- One row per (accession, context_id, part, level) for every context of int_label and every published position of
-- int_page_name_cell. Parts: issuer and instrument_text (two sources) and the label-only parts heading_text (level 0 or
-- 1), rate_text, maturity_text, affiliation_marker, row_number, marker (source label, carried through).
-- From int_page_name_cell only issuer_text, instrument_text, rule_id and grade are read (controller ruling 18: nothing that
-- encodes how the page cut depends on the label), so every row, cut or not, is compared like any other (N4, N5).
-- Columns:
--   value        the published value: the page's where the page has one, else the label's. Footnote marks removed and white
--                space made one space (macro name_norm), nothing else. A label read as a whole (unparsed) is taken without its
--                row number, affiliation text and marker (its core).
--   source       page | label.
--   rule_id      the rule that gave the value: the label_source rule (page) or the label_split rule or the label pattern (label).
--   grade        checked      the page value, and the label's part is equal to it (macro name_difference = agree), and the page rule
--                             is not graded matches_few_rows or owner (those two grades are kept: a rule accepted on under 5 rows is
--                             still matches_few_rows, an owner-accepted rule is still owner).
--                untested     the page value where the label has no such part, or where the label differs (the page value is still
--                             published, the label value is held in int_text_name_held); and every label value (source label).
--                For the label-only parts: the part's own grade.
--   status       agree | differ | page_only | label_only  (page_only: the label has no such part).
--   difference_kind  where status is differ: case_only, punctuation_only, label_longer, page_longer, different.
--   other_value, other_rule_id  the other source's value (normalised) and rule; null where it has none.
--   is_published the context is a published position.
-- No pass mark: the share that agrees is reported (int_text_name_agreement), not gated.
-- Agreement with the page or the label is consistency, not correctness: both are typed by the same filer and no page
-- was read by a person.
{% set mark = "(select pattern from " ~ ref('page_name_mark_pattern') ~ " where pattern_id = 'footnote_digit_mark')" %}
with ctx as (
    select accession, context_id, cik, report_date, true as is_published from {{ ref('int_page_name_cell') }}
    union
    select accession, context_id, cik, report_date, false from {{ ref('int_label') }}
)

, ctx_one as (
    select accession, context_id, min(cik) as cik, min(report_date) as report_date, bool_or(is_published) as is_published
    from ctx group by 1, 2
)

, lab as (
    select r.accession, r.context_id, l.label, r.core
    from {{ ref('int_label_read') }} r
    join {{ ref('int_label') }} l on l.accession = r.accession and l.context_id = r.context_id
)

, lpart as (
    select
        p.accession, p.context_id, p.part, p.level, p.rule_id, p.grade
        , nullif({{ name_norm("case when p.text = l.label then l.core else p.text end", mark) }}, '') as text
    from {{ ref('int_label_part') }} p
    join lab l on l.accession = p.accession and l.context_id = p.context_id
)

, two_source as (
    select c.accession, c.context_id, 'issuer' as part, null::integer as level
        , nullif({{ name_norm('pc.issuer_text', mark) }}, '') as page_value
        , pc.rule_id as page_rule_id, pc.grade as page_grade
        , lp.text as label_value, lp.rule_id as label_rule_id
    from ctx_one c
    left join {{ ref('int_page_name_cell') }} pc on pc.accession = c.accession and pc.context_id = c.context_id
    left join lpart lp on lp.accession = c.accession and lp.context_id = c.context_id and lp.part = 'issuer'
    union all
    select c.accession, c.context_id, 'instrument_text', null::integer
        , nullif({{ name_norm('pc.instrument_text', mark) }}, '')
        , pc.rule_id, pc.grade
        , lp.text, lp.rule_id
    from ctx_one c
    left join {{ ref('int_page_name_cell') }} pc on pc.accession = c.accession and pc.context_id = c.context_id
    left join lpart lp on lp.accession = c.accession and lp.context_id = c.context_id and lp.part = 'instrument_text'
)

, compared as (
    select
        t.*
        , case when page_value is not null and label_value is not null
               then {{ name_difference('page_value', 'label_value') }} end as comparison
    from two_source t
    where page_value is not null or label_value is not null
)

, two_out as (
    select
        accession, context_id, part, level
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
               else 'differ' end as status
        , case when comparison <> 'agree' then comparison end as difference_kind
        , case when page_value is not null then label_value else page_value end as other_value
        , case when page_value is not null then label_rule_id else page_rule_id end as other_rule_id
    from compared
)

, label_only as (
    select accession, context_id, part, level, text as value, 'label' as source, rule_id, grade
        , 'label_only' as status, null::varchar as difference_kind, null::varchar as other_value, null::varchar as other_rule_id
    from lpart
    where part not in ('issuer', 'instrument_text') and text is not null
)

, unioned as (
    select * from two_out
    union all
    select * from label_only
)

select u.*, c.cik, c.report_date, c.is_published
from unioned u
join ctx_one c on c.accession = u.accession and c.context_id = u.context_id
