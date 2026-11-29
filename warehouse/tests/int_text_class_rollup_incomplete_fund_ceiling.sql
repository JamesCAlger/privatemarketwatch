-- Text slice C task C4: positions published after corrections whose roll-up is incomplete (int_text_class_position rollup_status
-- incomplete: a combination of category, lien, type and issuer kind with a field that has no roll-up rule), per fund, at or under the
-- measured ceiling (var class_rollup_incomplete_max, keyed by cik; a missing key has ceiling 0). Measured 0 in every fund on 2026-11-29.
-- Warn: the read is kept; the combination is listed for the roll-up seed.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('class_rollup_incomplete_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select p.cik, count(*) as positions, coalesce(any_value(c.ceiling), 0) as ceiling
    , string_agg(distinct p.category || '/' || coalesce(p.lien, '-') || '/' || coalesce(p.instrument_type, '-') || '/'
        || p.issuer_kind_rollup, '; ') as combinations
from {{ ref('int_text_class_position') }} p
left join ceiling c on c.cik = p.cik
where p.rollup_status = 'incomplete'
group by p.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
