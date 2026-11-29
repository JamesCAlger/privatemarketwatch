-- Text slice L task L6 (2026-11-28): the bundle an agent is given for one PROPOSABLE name unit (int_text_name_unit_label.proposable, the same
-- units as int_text_name_worklist; today label_unparsed units with reason no_fit, proposal kind label_split). One row per such unit: unit_key.
-- The units are read from int_text_name_unit_label and not from the worklist because the worklist reads the printed page for its other kinds and
-- this model must have no page model among its ancestors (pytest test_name_bundle_has_no_page_or_production_column). Slice R's equivalent is
-- int_text_bundle. The agent proposes a RULE (a label_split pattern with named parts and cases); it never answers for a row.
--
-- WHAT IS IN IT, and what is NOT. Built from the label models, the printed headings, the fund's own rules and the tag presence only.
--   NOT in it: the printed issuer or instrument cell of any position, the page's text of any kind (owner 2026-11-27: the page leads, the
--   label is the check; the acceptance check compares the proposed part with the page AFTER the proposal, so the page text must not be
--   in the bundle: a proposal could copy it). NOT in it: any production name or value (pytest test_text_models_no_production.py and
--   test_name_bundle_has_no_page_or_production_column). No numbers: only whether a tagged term is PRESENT.
-- bundle_json, keys in this order:
--   unit_key, unit_kind, cik       the unit (cik is the filer's, for the controller).
--   first_report_date, last_report_date   of the unit's labels.
--   positions, distinct_labels     how many positions and distinct texts the unit holds.
--   shape_family                   the unit's family (macro label_family): W is a run of text, the separators are the characters of var
--                                  name_family_separators.
--   core_note                      one sentence: what a core is. The pattern is matched to the core in full.
--   labels                         up to var name_bundle_labels distinct cores, by md5 of the unit key and the core (the same on every build):
--                                  {core, positions, first_report_date, last_report_date, decorations_cut, tagged: {principal, shares,
--                                  spread}}. decorations_cut: which of row_number, affiliation, marker were cut out before the core.
--                                  tagged: presence of a principal, a share count and a spread fact on some position of the core.
--   headings_above                 the printed headings above the unit's positions: {level, text, positions}, most frequent first, at most 8.
--   fund_rules                     the fund's label_split rules in force during the unit's dates: {format, pattern, parts, valid_from,
--                                  valid_to, cut}. These are rules (data), not production values. The proposed pattern must not fit any
--                                  label such a rule already reads.
--   must_not_fit                   up to var name_bundle_negatives distinct cores that one of those rules reads today, same fund and dates.
--   caps                           the figures above and text_chars (var name_bundle_text_chars): each core is cut to that many characters.
-- Same filings, same bundle: every list has a total order. bundle_chars: length of bundle_json.
{% set text_chars = var('name_bundle_text_chars') %}
with unit as (
    select unit_key, unit_kind, cik, family, first_report_date, last_report_date, rows_in_unit, distinct_texts
    from {{ ref('int_text_name_unit_label') }}
    where proposable and proposal_kind = 'label_split'
)

, member as (
    select m.*
    from {{ ref('int_text_name_unit_member') }} m
    join unit u on u.unit_key = m.unit_key
)

, core_row as (
    select unit_key, core
        , count(*) as positions
        , min(report_date) as first_report_date, max(report_date) as last_report_date
        , bool_or(has_principal) as has_principal, bool_or(has_shares) as has_shares, bool_or(has_spread) as has_spread
        , list_sort(list_distinct(flatten(list(decorations)))) as decorations
    from member
    group by 1, 2
)

, core_pick as (
    select *, row_number() over (partition by unit_key order by md5(unit_key || '|' || core), core) as rk
    from core_row
)

, label_list as (
    select unit_key
        , list({
            'core': left(core, {{ text_chars }}),
            'positions': positions,
            'first_report_date': cast(first_report_date as varchar),
            'last_report_date': cast(last_report_date as varchar),
            'decorations_cut': decorations,
            'tagged': {'principal': has_principal, 'shares': has_shares, 'spread': has_spread}
        } order by rk) as labels
    from core_pick
    where rk <= {{ var('name_bundle_labels') }}
    group by 1
)

, heading_row as (
    select m.unit_key, h.heading_level, trim(h.text) as text, count(*) as positions
    from member m
    join {{ ref('int_position_heading') }} h on h.accession = m.accession and h.context_id = m.context_id
    where h.text is not null and trim(h.text) <> ''
    group by 1, 2, 3
)

, heading_rank as (
    select *, row_number() over (partition by unit_key order by positions desc, heading_level, text) as rk from heading_row
)

, heading_list as (
    select unit_key
        , list({'level': heading_level, 'text': left(text, {{ text_chars }}), 'positions': positions} order by rk) as headings_above
    from heading_rank
    where rk <= 8
    group by 1
)

, fund_rule as (
    select u.unit_key, r.rule_id
        , json_extract_string(r.parameter, '$.format') as format
        , json_extract_string(r.parameter, '$.pattern') as pattern
        , json_extract(r.parameter, '$.parts') as parts
        , json_extract(r.parameter, '$.cut') as cut
        , r.valid_from, r.valid_to
    from unit u
    join {{ ref('stg_reading_rule') }} r
        on r.cik = u.cik and r.action = 'label_split'
        and (r.valid_from is null or r.valid_from <= u.last_report_date)
        and (r.valid_to is null or r.valid_to >= u.first_report_date)
)

, rule_list as (
    select unit_key
        , list({'format': format, 'pattern': pattern, 'parts': parts, 'valid_from': nullif(cast(valid_from as varchar), ''),
                'valid_to': nullif(cast(valid_to as varchar), ''), 'cut': cut} order by format, rule_id) as fund_rules
    from fund_rule
    group by 1
)

, negative as (
    select u.unit_key, r.core
        , row_number() over (partition by u.unit_key order by md5(u.unit_key || '|' || r.core), r.core) as rk
    from unit u
    join (
        select distinct cik, report_date, core from {{ ref('int_label_read') }} where status = 'fund'
    ) r on r.cik = u.cik and r.report_date between u.first_report_date and u.last_report_date
    where r.core <> ''
)

, negative_list as (
    select unit_key, list(left(core, {{ text_chars }}) order by rk) as must_not_fit
    from negative
    where rk <= {{ var('name_bundle_negatives') }}
    group by 1
)

, bundle as (
    select
        u.unit_key
        , u.cik
        , u.unit_kind
        , to_json({
            'unit_key': u.unit_key,
            'unit_kind': u.unit_kind,
            'cik': u.cik,
            'first_report_date': cast(u.first_report_date as varchar),
            'last_report_date': cast(u.last_report_date as varchar),
            'positions': u.rows_in_unit,
            'distinct_labels': u.distinct_texts,
            'shape_family': u.family,
            'core_note': 'A core is an identifier label with its row number, affiliation text and marker phrase already cut out; a pattern is matched to the whole core. A core that is not listed under labels may differ in the words but not in structure.',
            'labels': ll.labels,
            'headings_above': coalesce(hl.headings_above, []),
            'fund_rules': coalesce(rl.fund_rules, []),
            'must_not_fit': coalesce(nl.must_not_fit, []),
            'caps': {'labels': {{ var('name_bundle_labels') }}, 'must_not_fit': {{ var('name_bundle_negatives') }}, 'text_chars': {{ text_chars }}}
        })::varchar as bundle_json
    from unit u
    left join label_list ll on ll.unit_key = u.unit_key
    left join heading_list hl on hl.unit_key = u.unit_key
    left join rule_list rl on rl.unit_key = u.unit_key
    left join negative_list nl on nl.unit_key = u.unit_key
)

select unit_key, cik, unit_kind, bundle_json, length(bundle_json) as bundle_chars
from bundle
