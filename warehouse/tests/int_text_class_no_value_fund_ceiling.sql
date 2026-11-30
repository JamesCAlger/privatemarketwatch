-- Text slice C task C4: published positions of the read with no value, per field and fund (int_text_class_read status no_value, all
-- quarters), at or under the measured ceiling (var class_no_value_max, keyed by field then cik; a missing key has ceiling 0; values in
-- dbt_project.yml). Fields category, lien (a category that takes a lien and no lien stated) and instrument_type. issuer_kind is not
-- counted: no_value is its normal state (the default company is applied at the roll-up). Warn: a rise is a text with no class value,
-- listed, never guessed.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for f, funds in var('class_no_value_max', {}).items() %}{% for k, v in funds.items() %}, ('{{ f }}', '{{ k }}', {{ v }}){% endfor %}{% endfor %}
    ) t(field, cik, ceiling)
)
select r.field, r.cik, count(*) as positions, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_text_class_read') }} r
left join ceiling c on c.field = r.field and c.cik = r.cik
where r.is_published and r.status = 'no_value' and r.field in ('category', 'lien', 'instrument_type')
group by r.field, r.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
