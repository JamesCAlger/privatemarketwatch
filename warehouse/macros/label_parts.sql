{#
  Text slice L task L1: locate the affiliation segment and the trailing row number in a label.
  rel: a relation (a CTE name or a ref) with a column `label` (the text to read) and any other columns, which are kept.
  Adds, to every row:
    affiliation_lead_start                                 where the whole match of the seed's affiliation pattern begins
                                                            (the pattern's own lead, the pipe before the text; L3 fix round 1)
    affiliation_text, affiliation_start, affiliation_end   the segment, by 1-based character position in `label`
                                                            (null when the label carries none)
    row_number_text, row_number_start, row_number_end      the candidate trailing number, by shape alone (null when
                                                            none, or when row_number_exclude names the label's tail)
    row_number_shape_excluded                              true where a number ends the label but the seed's
                                                            row_number_exclude pattern says the digits belong to a
                                                            tranche or series name (the number is then not a candidate)
    affiliation_rule_id, row_number_rule_id                the seed rows (label_part_pattern.pattern_id) that located
    affiliation_grade, row_number_grade                    their grade
  Nothing is removed from `label`. The patterns are the seed's (label_part_pattern): one row per part, one capture
  group each. The row number is looked for at the end of the label, or, where the affiliation segment ends the label,
  at the end of the text before the segment ("CFS Brands, LLC 2 | Non-Affiliated Issuer"): the text after the segment
  decides which (nothing after it: before it; something after it, such as " 1" or an instrument: the end of the label).
  Whether the page prints the number as part of the name is not decided here (int_label does).
#}
{% macro label_parts(rel) %}
with seed as (
    select
        max(pattern) filter (where part = 'affiliation') as aff_pattern
        , max(pattern) filter (where part = 'row_number') as num_pattern
        , max(pattern) filter (where part = 'row_number_exclude') as excl_pattern
        , max(pattern_id) filter (where part = 'affiliation') as aff_id
        , max(pattern_id) filter (where part = 'row_number') as num_id
        , max(grade) filter (where part = 'affiliation') as aff_grade
        , max(grade) filter (where part = 'row_number') as num_grade
    from {{ ref('label_part_pattern') }}
)

, seg as (
    select
        r.*
        , s.num_pattern, s.excl_pattern, s.aff_id, s.num_id, s.aff_grade, s.num_grade
        , regexp_extract(r.label, s.aff_pattern, 0) as aff_whole
        , nullif(regexp_extract(r.label, s.aff_pattern, 1), '') as aff_text
    from {{ rel }} r
    cross join seed s
)

, located as (
    select
        *
        , case when aff_text is not null then strpos(label, aff_whole) + length(aff_whole) - length(aff_text) end
            as aff_start
        , case when aff_text is not null then strpos(label, aff_whole) + length(aff_whole) - 1 end as aff_end
        , case when aff_text is not null then strpos(label, aff_whole) end as aff_lead_start
    from seg
)

, tail as (
    -- the text a row number is looked for at the end of, cut at its right edge
    select
        *
        , regexp_replace(
            case
                when aff_text is null then label
                when trim(substr(label, aff_end + 1)) <> '' then label
                -- the text before the segment's whole match (the seed pattern's own lead, final fix wave 16a: no separator literal here)
                else substr(label, 1, aff_lead_start - 1)
            end, '\s+$', '') as tail_text
    from located
)

, numbered as (
    select
        *
        , nullif(regexp_extract(tail_text, num_pattern, 1), '') as num_text
        , regexp_matches(tail_text, excl_pattern) as excl_hit
    from tail
)

select
    * exclude (num_pattern, excl_pattern, aff_id, num_id, aff_grade, num_grade, aff_whole, aff_text, aff_start, aff_end,
               aff_lead_start, tail_text, num_text, excl_hit)
    , aff_lead_start as affiliation_lead_start
    , aff_text as affiliation_text
    , aff_start as affiliation_start
    , aff_end as affiliation_end
    , case when num_text is not null and not excl_hit then num_text end as row_number_text
    , case when num_text is not null and not excl_hit then length(tail_text) - length(num_text) + 1 end
        as row_number_start
    , case when num_text is not null and not excl_hit then length(tail_text) end as row_number_end
    , num_text is not null and excl_hit as row_number_shape_excluded
    , case when aff_text is not null then aff_id end as affiliation_rule_id
    , case when aff_text is not null then aff_grade end as affiliation_grade
    , case when num_text is not null and not excl_hit then num_id end as row_number_rule_id
    , case when num_text is not null and not excl_hit then num_grade end as row_number_grade
from numbered
{% endmacro %}
