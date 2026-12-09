-- Slice I task I1: what the member rules say about each industry block (int_block_check innermost_kind industry), per fund and
-- block status. Block, member and heading above the block as in q_i1_2. outcome:
--   name_equal        the member names the heading by string (macros industry_member_name_key / industry_heading_name_key,
--                     written out here)
--   rule_names_it     an industry_member rule in force at the block's report date maps the member to the heading's key
--   rule_names_other  a rule in force maps the member to another key (the block's heading differs from what the rule says)
--   no_rule           neither: a member that names a company, another industry or a section, listed for task I3
--   no_heading        no heading at the fund's level above the block
-- Use mode 'list' (the last select) for the no_rule and rule_names_other pairs. Read only.
with b as (
    select b.accession, b.cik, b.report_date, b.schedule_seq, b.block_key, b.context_id, b.status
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
    select b.cik, b.report_date, b.status, m.member, n.norm_text as heading_key, n.text as heading
        , regexp_replace(lower(regexp_replace(regexp_replace(split_part(m.member, ':', 2), 'Member$', ''), 'Sector$', '')), '[^a-z0-9]|and', '', 'g') as mk
        , regexp_replace(n.norm_text, '[^a-z0-9]|and', '', 'g') as hk
    from b
    left join mem m on m.accession = b.accession and m.block_key = b.block_key
    left join nearest n on n.accession = b.accession and n.block_key = b.block_key
)
, o as (
    select j.*, r.industry_key as rule_key
        , case
            when j.heading_key is null then 'no_heading'
            when j.mk = j.hk then 'name_equal'
            when r.industry_key = j.heading_key then 'rule_names_it'
            when r.industry_key is not null then 'rule_names_other'
            else 'no_rule'
          end as outcome
    from j
    left join int_industry_member_rule r
        on r.cik = j.cik and r.member = j.member
        and (r.valid_from is null or j.report_date >= r.valid_from) and (r.valid_to is null or j.report_date <= r.valid_to)
)
select cik, outcome, count(*) as blocks, count(distinct member || '|' || coalesce(heading_key, '')) as pairs
    , string_agg(distinct case when outcome in ('no_rule', 'rule_names_other') then member || ' over ' || heading end, '; ') as listed
from o
group by cik, outcome
order by cik, outcome
