-- Slice I task I3 part B: HPS's unlabelled industry subtotals (label_kind none, to 2025-12-31) by filing role and the industry
-- block check: block status, check_status and named_by (int_industry_block joined to int_block_check for the label kind). Says
-- whether the block the rule opened ties and whether the tagged member names the heading it opened at (string or rule).
select b.filing_role, b.block_status, b.check_status, coalesce(b.named_by, '') as named_by, count(*) as blocks
    , sum(b.positions_published) as positions_published
from int_industry_block b
join int_block_check c on c.accession = b.accession and c.row_index = b.row_index
where b.cik = '0001838126' and c.label_kind = 'none' and b.report_date <= date '2025-12-31'
group by all
order by 1, 2, 3, 4
