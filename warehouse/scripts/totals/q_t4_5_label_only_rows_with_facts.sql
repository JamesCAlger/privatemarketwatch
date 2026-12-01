-- T4 defect 2 sizing (on the T3 build): rows of schedule tables with a header, below the header, that carry facts
-- (row_fact_count > 0) and print one non-empty cell. Per fund: rows; how many have every placed fact nil (no value),
-- every placed fact on an aggregate context, the next non-empty row in the table a position's row; the label a "Total"
-- label (seed role_pattern r4_total). Read-only. Run from warehouse/.
with ht as (
    select t.accession, t.table_index, t.cik, t.header_last_row_in_table
    from int_page_table t where t.header_status in ('one_line', 'two_lines')
)
, dr as (
    select c.accession, c.table_index, c.row_index, c.row_in_table, max(c.row_fact_count) as fc, count(*) as ne
        , min(c.text) as text, any_value(h.cik) as cik
    from int_page_cell c
    join ht h on h.accession = c.accession and h.table_index = c.table_index and c.row_in_table > h.header_last_row_in_table
    group by 1, 2, 3, 4
)
, nx as (
    select d.*, lead(d.row_index) over (partition by d.accession, d.table_index order by d.row_in_table) as next_row
    from dr d
)
, pos as (select distinct accession, row_index from int_page_position where placement_status = 'one_row')
, facts as (
    select fp.accession, fp.row_index
        , bool_and(coalesce(f.is_nil, false) or f.value_numeric is null and f.value_text is null) as all_nil
        , bool_and(x.role = 'aggregate') as all_aggregate
        , string_agg(distinct x.role || '/' || x.role_rule, ',') as roles
    from stg_filed_fact_placement fp
    join stg_filed_fact f on f.accession = fp.accession and f.fact_id = fp.fact_id
    left join int_source_row x on x.accession = fp.accession and x.context_id = fp.context_id
    group by 1, 2
)
, pat as (select max(pattern) filter (where pattern_id = 'r4_total') as p from role_pattern)
select n.cik, f.all_nil, f.all_aggregate, p.row_index is not null as next_is_position
    , regexp_matches(lower(n.text), pt.p) as total_label
    , count(*) as rows_, count(distinct n.accession) as filings, string_agg(distinct f.roles, ';')[1:80] as roles
    , string_agg(distinct n.text, ' | ')[1:200] as texts
from nx n
join facts f on f.accession = n.accession and f.row_index = n.row_index
cross join pat pt
left join pos p on p.accession = n.accession and p.row_index = n.next_row
where n.fc > 0 and n.ne = 1
group by 1, 2, 3, 4, 5 order by 1, 2, 3, 4, 5
