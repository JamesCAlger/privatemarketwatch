-- Text slice L final fix wave (2026-11-28, ruling 34): positions published after corrections that have NO printed row, per fund, stay at or
-- under the fund's measured ceiling (var name_no_page_row_max, keyed by cik; the reason for each number is in dbt_project.yml; a fund with no
-- key has ceiling 0). These positions are the whole gap between the page basis (63,725) and the one published basis after corrections
-- (63,785) on 2026-11-28: 60 = 10 + 50. A rise is a new position a correction made published without a printed row: its name comes from the
-- label or a correction only, never from the page. Fails the build above the ceiling.
with ceiling as (
    select * from (values
    {% for k, v in var('name_no_page_row_max').items() %}('{{ k }}', {{ v }}){% if not loop.last %}, {% endif %}{% endfor %}
    ) t(cik, ceiling)
)
select n.cik, count(*) as positions, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_name_corrected') }} n
left join ceiling c on c.cik = n.cik
where n.field = 'issuer' and n.is_published and not n.has_page_row
group by n.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
