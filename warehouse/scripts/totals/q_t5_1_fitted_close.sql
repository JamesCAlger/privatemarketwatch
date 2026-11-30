-- T5 exploration (FITTED filings only, read from scripts/totals/holdout_2026-11-30.csv): printed total rows of status
-- aggregate per fund and close_by, twins, label kinds. Read-only. Run from warehouse/.
with fitted as (
    select lpad(cast(cik as varchar), 10, '0') as cik, accession
    from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true) where role = 'fitted'
)
select t.cik, c.close_by, t.label_kind, (t.twin_of is not null) as is_twin, array_to_string(t.kinds, ',') as kinds
    , count(*) as n
from int_page_total_row t
semi join fitted f on f.accession = t.accession
left join int_page_heading_close c on c.accession = t.accession and c.row_index = t.row_index
where t.status = 'aggregate'
group by all order by 1, 2, 3, 4, 5
