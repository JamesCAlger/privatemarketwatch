-- Text slice C task C3: heading texts above a published position that hold a class screen word (seed class_screen_word) and have
-- no class_text rule (int_class_text_screen), per fund, at or under var class_text_screen_max (keyed by cik; a fund with no key has
-- ceiling 0). Measured 2026-11-29 after the C3 mapping: 0 in every fund (every such heading has a class rule or an explicit
-- states_no_class rule with a note). A rise is a new class-worded heading in a new filing: map it or give it states_no_class.
-- Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('class_text_screen_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select s.cik, count(*) as headings
    , string_agg(s.text_printed || ' (' || s.positions || ')', '; ' order by s.positions desc) as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_class_text_screen') }} s
left join ceiling ce on ce.cik = s.cik
group by s.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
