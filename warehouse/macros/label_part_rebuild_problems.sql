{#
  Text slice L task L3 fix round 1: the rebuild check of int_label_part, as a macro so a test can run it on invented parts.
  lab_sql:   a query giving accession, context_id, label, separators (VARCHAR[]: the separators the label's rule declares).
  parts_sql: a query giving accession, context_id, part, text, part_start, part_end, lead_text (null, or the text that leads
         the part and may sit in the gap before it: the lead of an affiliation segment, from int_label).
  Returns one row per label that fails, with a problem. Gaps are read from the label itself (the text between one part's
  end and the next part's start), so rebuilt = gaps + part texts equals the label whenever the parts do not overlap and
  each part's text is what the label holds at its positions. The check that CAN fail on its own is bad_gap: a gap that
  holds anything but white space, the declared separators and the part's lead text (a part that drops characters leaves
  them in a gap). 'rebuild differs' can only fire on overlap or a text that is not what the label holds at its positions;
  tests/int_label_part_cuts.sql tests those two directly.
#}
{% macro label_part_rebuild_problems(lab_sql, parts_sql) %}
with lab as (
    {{ lab_sql }}
)
, parts as (
    {{ parts_sql }}
)
, ordered as (
    select
        p.accession, p.context_id, p.part, p.text, p.part_start, p.part_end, p.lead_text
        , coalesce(lag(p.part_end) over w, 0) as prev_end
    from parts p
    window w as (partition by p.accession, p.context_id order by p.part_start, p.part_end)
)
, gap as (
    select
        o.accession, o.context_id
        , substr(l.label, o.prev_end + 1, greatest(o.part_start - o.prev_end - 1, 0)) as gap_text
        , o.text, o.part_start
        , case when o.lead_text is not null then list_append(l.separators, o.lead_text) else l.separators end as separators
    from ordered o join lab l on l.accession = o.accession and l.context_id = o.context_id
)
, tail as (
    select l.accession, l.context_id, substr(l.label, max(o.part_end) + 1) as tail_text
    from lab l join ordered o on o.accession = l.accession and o.context_id = l.context_id
    group by l.accession, l.context_id, l.label
)
, rebuilt as (
    select g.accession, g.context_id
        , string_agg(g.gap_text || g.text, '' order by g.part_start) as body
        , bool_or(trim(list_reduce(g.separators, (acc, s) -> replace(acc, s, ''), g.gap_text)) <> '') as bad_gap
    from gap g group by 1, 2
)
select l.accession, l.context_id, l.label
    , case when rb.accession is null then 'no parts'
           when rb.body || coalesce(t.tail_text, '') <> l.label then 'rebuild differs'
           else 'gap holds more than separators' end as problem
from lab l
left join rebuilt rb on rb.accession = l.accession and rb.context_id = l.context_id
left join tail t on t.accession = l.accession and t.context_id = l.context_id
where rb.accession is null
   or rb.body || coalesce(t.tail_text, '') <> l.label
   or rb.bad_gap
   or trim(list_reduce(l.separators, (acc, s) -> replace(acc, s, ''), coalesce(t.tail_text, ''))) <> ''
{% endmacro %}
