-- Text slice L task L3: every part of a label sits where it says. part_start and part_end are inside the label,
-- start <= end, substr(label, part_start, part_end - part_start + 1) = text, no two parts of one label overlap, every
-- part carries a rule_id and a grade, and the part name is one of the eight. Ceiling 0: a part that does not cut its
-- text out of the label is not a part.
with p as (
    select p.*, l.label
        , lag(p.part_end) over (partition by p.accession, p.context_id order by p.part_start, p.part_end) as prev_end
    from {{ ref('int_label_part') }} p
    join {{ ref('int_label') }} l on l.accession = p.accession and l.context_id = p.context_id
)
select accession, context_id, part, level, part_start, part_end, text
    , case
        when part_start is null or part_end is null then 'no position'
        when part_start < 1 or part_end > length(label) or part_start > part_end then 'outside the label'
        when substr(label, part_start, part_end - part_start + 1) <> text then 'text differs from label at position'
        when prev_end >= part_start then 'overlaps the part before'
        when rule_id is null or grade is null then 'no rule or grade'
        when part not in ('issuer', 'instrument_text', 'heading_text', 'rate_text', 'maturity_text',
                          'affiliation_marker', 'row_number', 'marker') then 'unknown part'
        when (part = 'heading_text') <> (level is not null) then 'level only on heading_text'
      end as problem
from p
where part_start is null or part_end is null or part_start < 1 or part_end > length(label) or part_start > part_end
   or substr(label, part_start, part_end - part_start + 1) <> text
   or prev_end >= part_start
   or rule_id is null or grade is null
   or part not in ('issuer', 'instrument_text', 'heading_text', 'rate_text', 'maturity_text',
                   'affiliation_marker', 'row_number', 'marker')
   or (part = 'heading_text') <> (level is not null)
