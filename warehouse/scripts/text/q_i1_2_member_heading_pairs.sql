-- Slice I task I1: tagged industry members against the heading above their block, grouped by (fund, member, heading key)
-- over every block status, to write the industry_member rules. Blocks, member and heading as in q_i0_18 (int_block_check
-- innermost_kind industry; the member on us-gaap:EquitySecuritiesByIndustryAxis; the nearest heading of the fund's industry
-- level, Apollo 1, the others 0, at or above the open row, or above the total row where the block has no open row).
-- heading_key: int_page_heading.norm_text (macro page_heading_key). name_equal: the string test of macros industry_member_name_key
-- and industry_heading_name_key (letters and digits, lower case, the letters 'and' removed; the member without its prefix,
-- 'Member' and a trailing 'Sector'), written out here because a script cannot call a macro. members_headings: how many heading
-- keys the member sits under in the fund. Read only.
with b as (
    select b.accession, b.cik, b.report_date, b.schedule_seq, b.row_index, b.open_row_index, b.block_key, b.context_id, b.status
        , case when b.cik = '0001837532' then 1 else 0 end as lvl
        , coalesce(b.open_row_index, b.row_index - 1) as anchor_row
    from int_block_check b where b.innermost_kind = 'industry'
)
, mem as (
    select b.accession, b.block_key, any_value(m.member) filter (where m.axis like '%EquitySecuritiesByIndustryAxis') as member
    from b join stg_filed_context_member m on m.accession = b.accession and m.context_id = b.context_id
    group by 1, 2
)
, nearest as (
    select b.accession, b.block_key, h.text, h.norm_text
    from b asof join int_page_heading h
        on h.accession = b.accession and h.schedule_seq = b.schedule_seq and h.level = b.lvl and h.row_index <= b.anchor_row
)
, j as (
    select b.cik, b.report_date, b.status, m.member, n.norm_text as heading_key, n.text
        , regexp_replace(lower(regexp_replace(regexp_replace(split_part(m.member, ':', 2), 'Member$', ''), 'Sector$', '')), '[^a-z0-9]|and', '', 'g') as mk
        , regexp_replace(n.norm_text, '[^a-z0-9]|and', '', 'g') as hk
    from b
    left join mem m on m.accession = b.accession and m.block_key = b.block_key
    left join nearest n on n.accession = b.accession and n.block_key = b.block_key
)
, g as (
    select cik, member, heading_key, mode(text) as heading_example, any_value(mk = hk) as name_equal
        , count(*) as blocks, string_agg(distinct status, ',' order by status) as statuses
        , min(report_date) as first_quarter, max(report_date) as last_quarter
    from j group by all
)
select g.*, count(*) over (partition by cik, member) as members_headings
from g
qualify not coalesce(name_equal, false) or count(*) over (partition by cik, member) > 1
order by cik, member, first_quarter
