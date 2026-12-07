-- Slice I task I0 (c): tagged industry subtotals (int_block_check innermost_kind 'industry'), one row per fund, block
-- status, industry member and heading above the block (CSV docs/i0_industry_subtotal_members.csv). Member: the block's
-- total context member on us-gaap:EquitySecuritiesByIndustryAxis (stg_filed_context_member; every industry block has
-- exactly one). other_axes: the context's other axes. Heading above the block: the nearest heading of the fund's industry
-- level (Apollo 1, the others 0) at or above the block's open row (open_row_index) in the same filing and schedule, or,
-- where the block has no open row (HPS's unlabelled subtotals), above its total row (heading_source says which).
-- open_row_heading: the heading printed on the open row itself, whatever its level. names_heading compares the member's
-- local name (without the prefix, "Member" and a trailing "Sector") with the heading (without " (continued)"), both reduced
-- to letters and digits with the word "and" removed: equal, contains (one inside the other), or differs. A string test,
-- not a reading of meaning.
with b as (
    select b.accession, b.cik, b.report_date, b.schedule_seq, b.row_index, b.open_row_index, b.block_key, b.context_id,
        b.status, b.printed_label
        , case when b.cik = '0001837532' then 1 else 0 end as lvl
        , coalesce(b.open_row_index, b.row_index - 1) as anchor_row
    from int_block_check b where b.innermost_kind = 'industry'
)
, mem as (
    select b.accession, b.block_key, any_value(m.member) filter (where m.axis like '%EquitySecuritiesByIndustryAxis') as member,
        string_agg(distinct m.axis, ',' order by m.axis) filter (where m.axis not like '%EquitySecuritiesByIndustryAxis') as other_axes
    from b join stg_filed_context_member m on m.accession = b.accession and m.context_id = b.context_id
    group by 1, 2
)
, at_open as (
    select b.accession, b.block_key, h.text from b join int_page_heading h on h.accession = b.accession and h.row_index = b.open_row_index
)
, nearest as (
    select b.accession, b.block_key, h.text
    from b asof join int_page_heading h
        on h.accession = b.accession and h.schedule_seq = b.schedule_seq and h.level = b.lvl and h.row_index <= b.anchor_row
)
, j as (
    select b.cik, b.report_date, b.status, m.member, m.other_axes, b.printed_label, o.text as open_row_heading,
        trim(regexp_replace(n.text, '\s*\(\s*continued\s*[)0]?\s*$', '', 'i')) as heading,
        case when b.open_row_index is not null then 'at_or_above_open_row' else 'above_total_row' end as heading_source
    from b
    left join mem m on m.accession = b.accession and m.block_key = b.block_key
    left join at_open o on o.accession = b.accession and o.block_key = b.block_key
    left join nearest n on n.accession = b.accession and n.block_key = b.block_key
)
, k as (
    select j.*,
        regexp_replace(lower(regexp_replace(regexp_replace(split_part(member, ':', 2), 'Member$', ''), 'Sector$', '')), '[^a-z0-9]|and', '', 'g') as mk,
        regexp_replace(lower(heading), '[^a-z0-9]|and', '', 'g') as hk
    from j
)
select cik, status, member, heading, heading_source,
    case when hk is null or mk is null then 'no_heading_or_member' when mk = hk then 'equal'
         when contains(mk, hk) or contains(hk, mk) then 'contains' else 'differs' end as names_heading,
    count(*) as blocks, min(report_date) as first_quarter, max(report_date) as last_quarter,
    any_value(other_axes) as other_axes, any_value(printed_label) as printed_label,
    count(*) filter (where open_row_heading is not null and lower(trim(regexp_replace(open_row_heading, '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'))) <> lower(heading)) as open_row_heading_differs,
    any_value(open_row_heading) as open_row_heading_example
from k
group by all
order by cik, status, member, heading
