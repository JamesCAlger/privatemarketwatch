-- Slice 6 S7 (2026-12-15): the two block rise guards that warn (baseline_int_block_layout_not_described,
-- baseline_int_block_no_membership): per fund, layout findings and no-membership blocks today, against the vars
-- block_layout_findings_max and block_no_membership_max (copied here by hand from dbt_project.yml). Read-only.
with ceil(cik, layouts_max, blocks_max) as (
    values ('0001287750', 1, 6), ('0001803498', 3, 19), ('0001812554', 1, 3), ('0001837532', 2, 953), ('0001838126', 1, 11)
)
, lay as (
    select cik, count(*) as layouts, sum(blocks) as layout_blocks, min(first_report_date) as first_date, max(last_report_date) as last_date
    from main.int_block_finding where finding_kind = 'layout_not_described' group by 1
)
, blk as (
    select cik, count(*) as blocks from main.int_block where membership_status = 'no_membership' group by 1
)
select c.cik, l.layouts, c.layouts_max, l.layout_blocks, b.blocks, c.blocks_max, l.first_date, l.last_date
from ceil c left join lay l using (cik) left join blk b using (cik)
order by 1
