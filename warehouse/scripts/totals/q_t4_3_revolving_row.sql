-- T4 defect 2: the printed rows whose text holds 'debt commitments' and that carry facts (row_fact_count > 0), in the
-- schedule tables, with what int_page_total_row says of them and the next rows. Read-only. Run from warehouse/.
with r as (
    select distinct c.accession, c.table_index, c.row_index, c.row_in_table, c.row_fact_count, s.cik, s.report_date
    from int_page_cell c
    join int_page_schedule s on s.accession = c.accession and s.table_index = c.table_index
    where c.row_fact_count > 0 and lower(c.text) like '%debt commitments%'
)
select r.cik, r.report_date, r.accession, r.table_index, r.row_index, r.row_fact_count
    , t.status, t.label_kind, t.printed_label, array_to_string(t.kinds, ',') as kinds, t.level, t.role, t.role_rule
    , (select count(*) from int_page_position p where p.accession = r.accession and p.table_index = r.table_index
        and p.placement_status = 'one_row' and p.row_index > r.row_index) as positions_below_in_table
    , (select string_agg(distinct x.role || '/' || x.role_rule, ',') from stg_filed_fact_placement fp
        join int_source_row x on x.accession = fp.accession and x.context_id = fp.context_id
        where fp.accession = r.accession and fp.row_index = r.row_index) as roles_on_row
from r
left join int_page_total_row t on t.accession = r.accession and t.row_index = r.row_index
order by r.report_date, r.row_index
