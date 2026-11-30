-- Text slice C task C3: a class_text rule that matches no published text in its dates (a dead rule: a typo in a key, a text no
-- longer printed, a heading text that is never above a published position). Per fund, at or under var class_text_dead_max
-- (keyed by cik; a fund with no key has ceiling 0). Measured 2026-11-29: 0 in every fund; a dead rule needs a note saying why it is
-- kept and a ceiling raised on purpose. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('class_text_dead_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select c.cik, sum(c.rules_dead) as dead_rules
    , string_agg(c.source || ': ' || c.text_key, '; ' order by c.text_key) as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_class_text_coverage') }} c
left join ceiling ce on ce.cik = c.cik
where c.rules_dead > 0
group by c.cik
having sum(c.rules_dead) > coalesce(any_value(ce.ceiling), 0)
