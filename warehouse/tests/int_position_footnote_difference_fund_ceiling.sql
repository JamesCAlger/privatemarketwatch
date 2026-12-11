-- Text slice F task F1: links only one route found whose cause is a difference inside the filing or is not settled
-- (int_position_footnote.difference_cause marker_without_tag, tag_without_marker, neighbour_row,
-- footnote_tags_reach_no_position), per fund and cause, at or under the ceiling (var footnote_route_difference_max, keyed by
-- cik then cause; no key is ceiling 0; reasons in dbt_project.yml). A rise is a new filing with more such differences, or a
-- read that went wrong: the rows are in int_position_footnote. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for cik, causes in var('footnote_route_difference_max', {}).items() %}{% for cause, v in causes.items() %}
    , ('{{ cik }}', '{{ cause }}', {{ v }}){% endfor %}{% endfor %}
    ) t(cik, difference_cause, ceiling)
)
select l.cik, l.difference_cause, count(*) as pairs, coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_position_footnote') }} l
left join ceiling ce on ce.cik = l.cik and ce.difference_cause = l.difference_cause
where l.difference_cause in ('marker_without_tag', 'tag_without_marker', 'neighbour_row', 'footnote_tags_reach_no_position')
group by l.cik, l.difference_cause
having count(*) > coalesce(any_value(ce.ceiling), 0)
