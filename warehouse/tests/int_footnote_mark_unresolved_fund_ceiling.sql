-- Text slice F task F1: markers printed on a published position's row that do not resolve to exactly one printed footnote
-- (int_footnote_mark.footnotes 0: no footnote of that number in the list after the table, or no list; 2 or more: the number
-- is printed twice in the list), per fund, at or under the fund's ceiling (var footnote_mark_unresolved_max, keyed by cik; a
-- fund with no key has ceiling 0; the reason for each number is in dbt_project.yml). A rise is a footnote list the read lost,
-- a number it misread or a filer's misprint: listed, never guessed. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('footnote_mark_unresolved_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select m.cik, count(*) as marks
    , string_agg(distinct m.accession || ' (' || m.label || ') x' || m.footnotes, '; ') as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_footnote_mark') }} m
left join ceiling ce on ce.cik = m.cik
where m.footnotes <> 1
group by m.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
