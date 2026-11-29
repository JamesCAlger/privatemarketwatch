-- Text slice L task L3 (2026-11-27): the label cut into parts. One row per (accession, context_id, part, level) of
-- every label in int_label. A part the label does not have has no row.
--
-- part_start, part_end   1-based positions in int_label.label (end inclusive): substr(label, part_start,
--                        part_end - part_start + 1) = text. (`end` is a SQL keyword: the columns are part_start, part_end.)
-- level                  only on heading_text (1 for the industry heading, 0 for the brand heading); null otherwise.
-- rule_id, grade         the rule that made the part: the label_split rule (or the global default) for the issuer,
--                        instrument_text, heading_text, rate_text and maturity_text parts; the label_part_pattern row
--                        of int_label for row_number, affiliation_marker and marker.
-- Parts: issuer, instrument_text, heading_text, rate_text, maturity_text, affiliation_marker, row_number, marker.
-- moved_bracket  (L11 A1) ')' on the issuer and the instrument_text part of a label whose cut moved a closing bracket from the end of the
--                tail back to the issuer ("A (B - Class A Units)": issuer "A (B", instrument "Class A Units", moved_bracket ')'); null otherwise.
--                The part texts and positions stay verbatim slices of the label (the bracket sits after the instrument, in the tail of the
--                label); the published issuer is the text with the bracket put back (macro name_label_parts). Macro label_part_rebuild_all
--                allows that bracket in the gaps and tail of THAT label only.
-- How the rebuild is held. The parts are not adjacent: the text between two parts, before the first and after the last,
-- is a GAP, not a row. Gaps are held as positions: the gap after a part is substr(label, part_end + 1, next_start -
-- part_end - 1). A label is rebuilt by taking, in order of part_start, each gap and then each part's text. A gap may
-- hold only white space and the separators the label's rule declares (parameter `separators`); the global default
-- declares none (constraint N1: macro label_part_rebuild_all in int_text_name_constraint, tested by tests/int_text_name_constraint_n1.sql).
--
-- How a label is cut (controller ruling 13):
--  1. int_label_read cuts the decorations int_label TOOK (row number, affiliation segment with its leading pipe,
--     marker) out of the label, leaving the core. The decoration parts come from int_label's own positions.
--  2. The rule that reads the label (named in int_label_read) is matched to the core in full. Each named group, in
--     order, is a part; the groups `affiliation_marker`, `marker` and `row_number` of a rule are not used (int_label
--     located them). A group that matched nothing has no row. Positions are found one part after the other in the
--     core (the first occurrence of the part's text after the end of the part before) and carried back to the label
--     through int_label_read.removed.
--  3. A group named `head` is cut at the printed headings (see int_label_read): heading_text level 1, heading_text
--     level 0 (if present) and the issuer.
--  4. A label with status unparsed gets one part: the whole label as the issuer through the default rule.
-- The issuer is held as printed: no case change, no legal-form stripping, no trimming beyond the cut.
-- Agreement with the page is consistency, not correctness; two different cuts can both rebuild. No page was read by a
-- person.
with recursive fund_rule as (
    select
        rule_id
        , json_extract_string(parameter, '$.pattern') as pattern
        , from_json(json_extract(parameter, '$.parts'), '["VARCHAR"]') as parts
        , json_extract_string(parameter, '$.cut.separator') as cut_separator
        , json_extract_string(parameter, '$.cut.occurrence') as cut_occurrence
        , json_extract_string(parameter, '$.cut.instrument_words') as cut_words
        , json_extract_string(parameter, '$.cut.tail_is_name') as cut_tail_is_name
    from {{ ref('stg_reading_rule') }}
    where action = 'label_split'
    union all
    select rule_id, pattern, ['issuer'] as parts, null::varchar as cut_separator, null::varchar as cut_occurrence
        , null::varchar as cut_words, null::varchar as cut_tail_is_name
    from {{ ref('label_split_default') }}
)

, slot as (
    select
        h.accession
        , h.context_id
        , h.core
        , h.rule_id
        , h.grade
        , h.removed
        , h.head_h1
        , h.head_h0
        , h.head_issuer
        , r.pattern
        , r.parts
        , r.cut_separator, r.cut_occurrence, r.cut_words, r.cut_tail_is_name
        , unnest(range(1, len(r.parts) + 1)) as idx
    from {{ ref('int_label_read') }} h
    join fund_rule r on r.rule_id = h.rule_id
    where h.status in ('fund', 'default')
)

, group_text as (
    select
        *
        , r_part as part
        , {{ label_group('core', 'pattern', 'idx') }} as grp
    from (select *, parts[idx] as r_part from slot) s
)

, cut_text as (
    -- a rule with a cut (parameter cut) cuts its issuer text at the separator, with the guard (macro label_dash_cut)
    {{ label_dash_cut("(select *, grp as txt from group_text)") }}
)

, named as (
    -- one row per part before positions: ord keeps the order of the groups; a head becomes up to three rows; a cut issuer two
    select accession, context_id, core, rule_id, grade, removed, idx * 10 as ord, part, null::integer as level, cut_head_slice as text
        , cut_bracket as moved_bracket
    from cut_text
    where part in ('issuer', 'instrument_text', 'rate_text', 'maturity_text') and grp <> ''
    union all
    select accession, context_id, core, rule_id, grade, removed, idx * 10 + 1, 'instrument_text', null::integer, cut_tail, cut_bracket
    from cut_text where part = 'issuer' and cut_tail is not null
    union all
    select accession, context_id, core, rule_id, grade, removed, idx * 10, 'heading_text', 1, head_h1, null::varchar
    from group_text where part = 'head' and head_h1 is not null
    union all
    select accession, context_id, core, rule_id, grade, removed, idx * 10 + 1, 'heading_text', 0, head_h0, null::varchar
    from group_text where part = 'head' and head_h0 is not null
    union all
    select accession, context_id, core, rule_id, grade, removed, idx * 10 + 2, 'issuer', null, head_issuer, null::varchar
    from group_text where part = 'head' and head_issuer is not null
)

, seq as (
    select *, row_number() over (partition by accession, context_id order by ord) as n from named
)

, loc as (
    select
        accession, context_id, core, rule_id, grade, removed, n, ord, part, level, text, moved_bracket
        , strpos(core, text) as cs
        , case when strpos(core, text) > 0 then strpos(core, text) + length(text) - 1 end as ce
    from seq
    where n = 1
    union all
    select
        s.accession, s.context_id, s.core, s.rule_id, s.grade, s.removed, s.n, s.ord, s.part, s.level, s.text, s.moved_bracket
        , case when p.ce is not null and strpos(substr(s.core, p.ce + 1), s.text) > 0
               then p.ce + strpos(substr(s.core, p.ce + 1), s.text) end as cs
        , case when p.ce is not null and strpos(substr(s.core, p.ce + 1), s.text) > 0
               then p.ce + strpos(substr(s.core, p.ce + 1), s.text) + length(s.text) - 1 end as ce
    from loc p
    join seq s on s.accession = p.accession and s.context_id = p.context_id and s.n = p.n + 1
)

, rule_part_all as (
    select
        accession
        , context_id
        , part
        , level
        , text
        , moved_bracket
        , len(list_filter(removed, x -> x.core_start > cs and x.core_start <= ce)) > 0 as spans
        , cs + coalesce(list_sum(list_transform(list_filter(removed, x -> x.core_start <= cs), x -> x.len)), 0)
            as part_start_raw
        , ce + coalesce(list_sum(list_transform(list_filter(removed, x -> x.core_start <= ce), x -> x.len)), 0)
            as part_end_raw
        , rule_id
        , grade
    from loc
)

, spanning as (
    -- a part whose text has a decoration int_label took cut out of the middle of it (a rule's cut crosses a marker, a
    -- row number or an affiliation segment): the cut cannot be a clean one and none is guessed; the label is read as
    -- the whole label an issuer (below) and int_label_outcome calls it unparsed (part_spans_decoration).
    select distinct accession, context_id from rule_part_all where spans
)

, rule_part as (
    select p.* exclude (spans) from rule_part_all p
    where not exists (select 1 from spanning s where s.accession = p.accession and s.context_id = p.context_id)
)

, readable as (
    select h.* from {{ ref('int_label_read') }} h
    where h.status in ('fund', 'default')
      and not exists (select 1 from spanning s where s.accession = h.accession and s.context_id = h.context_id)
)

, decoration as (
    select h.accession, h.context_id, 'row_number' as part, null::integer as level, l.row_number as text
        , l.row_number_start as part_start, l.row_number_end as part_end
        , l.row_number_rule_id as rule_id, l.row_number_grade as grade
    from readable h
    join {{ ref('int_label') }} l on l.accession = h.accession and l.context_id = h.context_id
    where true and l.row_number is not null
    union all
    select h.accession, h.context_id, 'affiliation_marker', null, l.affiliation_text
        , l.affiliation_start, l.affiliation_end, l.affiliation_rule_id, l.affiliation_grade
    from readable h
    join {{ ref('int_label') }} l on l.accession = h.accession and l.context_id = h.context_id
    where true and l.affiliation_text is not null
    union all
    select h.accession, h.context_id, 'marker', null, l.marker_text
        , l.marker_start, l.marker_end, l.marker_rule_id, l.marker_grade
    from readable h
    join {{ ref('int_label') }} l on l.accession = h.accession and l.context_id = h.context_id
    where true and l.marker_text is not null
)

, whole as (
    select h.accession, h.context_id, 'issuer' as part, null::integer as level, h.label as text
        , 1 as part_start, length(h.label) as part_end
        , case when s.accession is null then h.rule_id else d.rule_id end as rule_id
        , case when s.accession is null then h.grade else 'untested' end as grade
    from {{ ref('int_label_read') }} h
    cross join {{ ref('label_split_default') }} d
    left join spanning s on s.accession = h.accession and s.context_id = h.context_id
    where h.status = 'unparsed' or s.accession is not null
)

select accession, context_id, part, level, text, part_start_raw::bigint as part_start, part_end_raw::bigint as part_end, rule_id, grade
    , moved_bracket from rule_part
union all
select accession, context_id, part, level, text, part_start::bigint, part_end::bigint, rule_id, grade, null::varchar from decoration
union all
select accession, context_id, part, level, text, part_start::bigint, part_end::bigint, rule_id, grade, null::varchar from whole
