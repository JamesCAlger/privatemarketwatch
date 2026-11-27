-- Text slice L task L3, hard constraint N1 (severity warn per controller ruling 4, ceiling 0): the parts of a label, in
-- order of part_start, with the gaps between them, rebuild the label, and every gap holds only white space and the
-- separators the label's rule declares (parameter `separators`; the global default declares none). The gap before an
-- affiliation_marker may also hold a pipe: int_label_read cuts the pipe that leads an affiliation segment out of the core
-- with the segment, so the pipe belongs to that decoration and not to the rule's separators.
-- How separators are held: not as rows. The gap before a part is substr(label, previous part_end + 1, part_start -
-- previous part_end - 1); the tail after the last part is the last gap. rebuilt = every gap then every part text, in
-- order. A label fails if rebuilt differs from the label (a position that does not cut the text out, an overlap, a
-- part with no position) or if a gap holds anything but white space and declared separators.
-- What this cannot show: two different cuts of one label can both rebuild; a cut in the wrong place passes.
{{ config(severity='warn') }}
with label as (
    select r.accession, r.context_id, r.label, r.rule_id
        , coalesce(from_json(json_extract(s.parameter, '$.separators'), '["VARCHAR"]'), []::VARCHAR[]) as separators
    from {{ ref('int_label_read') }} r
    left join {{ ref('stg_reading_rule') }} s on s.rule_id = r.rule_id and s.action = 'label_split'
)
, ordered as (
    select
        p.accession, p.context_id, p.part, p.text, p.part_start, p.part_end
        , coalesce(lag(p.part_end) over w, 0) as prev_end
    from {{ ref('int_label_part') }} p
    window w as (partition by p.accession, p.context_id order by p.part_start, p.part_end)
)
, gap as (
    select
        o.accession, o.context_id
        , substr(l.label, o.prev_end + 1, greatest(o.part_start - o.prev_end - 1, 0)) as gap_text
        , o.text, o.part_start
        , case when o.part = 'affiliation_marker' then list_append(l.separators, '|') else l.separators end as separators
    from ordered o join label l on l.accession = o.accession and l.context_id = o.context_id
)
, tail as (
    select l.accession, l.context_id, substr(l.label, max(o.part_end) + 1) as tail_text
    from label l join ordered o on o.accession = l.accession and o.context_id = l.context_id
    group by l.accession, l.context_id, l.label
)
, rebuilt as (
    select g.accession, g.context_id
        , string_agg(g.gap_text || g.text, '' order by g.part_start) as body
        , bool_or(trim(list_reduce(g.separators, (acc, s) -> replace(acc, s, ''), g.gap_text)) <> '') as bad_gap
    from gap g group by 1, 2
)
select l.accession, l.context_id, l.label
    , case when rb.body || coalesce(t.tail_text, '') <> l.label then 'rebuild differs' else 'gap holds more than separators' end as problem
from label l
left join rebuilt rb on rb.accession = l.accession and rb.context_id = l.context_id
left join tail t on t.accession = l.accession and t.context_id = l.context_id
where rb.accession is null
   or rb.body || coalesce(t.tail_text, '') <> l.label
   or rb.bad_gap
   or trim(list_reduce(l.separators, (acc, s) -> replace(acc, s, ''), coalesce(t.tail_text, ''))) <> ''
