-- Text slice L task L3: published unparsed labels per fund stay at or under the fund's measured ceiling (var
-- label_unparsed_max; the reason for each number is in dbt_project.yml).
-- Final fix wave (2026-11-28, ruling 34): counted on the ONE published basis, after corrections (int_row_corrected is_published), and per
-- fund AND reason: the var is keyed by cik, then unparsed reason; a position with no printed row (no row of int_page_name_cell) has the
-- suffix _no_page_row on its reason, so the whole-label issuers a correction made published are counted under a key of their own. A fund or
-- reason with no key has ceiling 0. Fails the build above a ceiling.
-- L11 part B: a position with no row of int_page_name_cell whose printed row was found after corrections (int_name_corrected_page_cell
-- placement_status one_row) has the suffix _page_row_after_corrections instead: it has a printed row, but the label side could not use it
-- (int_position_heading has positions placed before corrections only, so a head cut has no headings there).
with ceiling as (
    select * from (values
    {% set ns = namespace(rows=[]) %}{% for cik, reasons in var('label_unparsed_max').items() %}{% for k, v in reasons.items() %}{% set ns.rows = ns.rows + ["('" ~ cik ~ "', '" ~ k ~ "', " ~ v ~ ")"] %}{% endfor %}{% endfor %}{{ ns.rows | join(', ') }}
    ) t(cik, reason_key, ceiling)
)

, unparsed as (
    select o.cik, coalesce(o.unparsed_reason, '')
        || case when pc.accession is not null then ''
                when npc.placement_status = 'one_row' then '_page_row_after_corrections'
                else '_no_page_row' end as reason_key
    from {{ ref('int_label_outcome') }} o
    join {{ ref('int_row_corrected') }} r on r.accession = o.accession and r.context_id = o.context_id and r.is_published
    left join {{ ref('int_page_name_cell') }} pc on pc.accession = o.accession and pc.context_id = o.context_id
    left join {{ ref('int_name_corrected_page_cell') }} npc on npc.accession = o.accession and npc.context_id = o.context_id
    where o.outcome = 'unparsed'
)

select u.cik, u.reason_key, count(*) as unparsed, coalesce(any_value(c.ceiling), 0) as ceiling
from unparsed u
left join ceiling c on c.cik = u.cik and c.reason_key = u.reason_key
group by u.cik, u.reason_key
having count(*) > coalesce(any_value(c.ceiling), 0)
