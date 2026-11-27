-- Text slice L task L3, hard constraint N1: the parts of a label, in order of part_start, with the gaps between them,
-- rebuild the label, and every gap holds only white space, the separators the label's rule declares (parameter
-- `separators`; the global default declares none) and the lead of the part it precedes (an affiliation segment's lead,
-- the pipe, as int_label reports it: affiliation_lead_start to affiliation_start - 1).
-- PLAINLY: the rebuild comparison is true by construction. Gaps are not stored; they are read from the label itself, so
-- gaps + part texts equal the label whenever the parts do not overlap and each text is what the label holds at its
-- positions (and those two are tested directly by int_label_part_cuts). The only check here that can fail on its own is
-- the gap check: a part that drops characters leaves them in a gap, which then holds more than separators. The macro
-- label_part_rebuild_problems does the work; tests/int_label_part_rebuild_cases.sql runs it on invented parts, including
-- one that drops characters. Two different cuts of one label can both pass: a cut in the wrong place is not seen.
-- Severity: warns on any row (controller ruling 4), fails above baseline_max.int_label_part_rebuild, measured 0 after L2
-- fix round 1 (patterns on the core text); it was 19 before (7 held numbers eaten by a pattern group, an eaten " 10", 11
-- marker cases). A rise is a part that drops text.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_label_part_rebuild']) }}
{% set lab_sql %}
    select r.accession, r.context_id, r.label
        , coalesce(from_json(json_extract(s.parameter, '$.separators'), '["VARCHAR"]'), []::VARCHAR[]) as separators
    from {{ ref('int_label_read') }} r
    left join {{ ref('stg_reading_rule') }} s on s.rule_id = r.rule_id and s.action = 'label_split'
{% endset %}
{% set parts_sql %}
    select p.accession, p.context_id, p.part, p.text, p.part_start, p.part_end
        , case when p.part = 'affiliation_marker' and l.affiliation_lead_start is not null
                    and l.affiliation_lead_start < l.affiliation_start
               then substr(l.label, l.affiliation_lead_start, l.affiliation_start - l.affiliation_lead_start) end as lead_text
    from {{ ref('int_label_part') }} p
    join {{ ref('int_label') }} l on l.accession = p.accession and l.context_id = p.context_id
{% endset %}
{{ label_part_rebuild_problems(lab_sql, parts_sql) }}