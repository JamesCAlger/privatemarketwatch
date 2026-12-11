-- Slice I task I0 (c): summary of docs/i0_industry_subtotal_members.csv (written from q_i0_18 by i0_export_lists.py): per
-- fund, block status and names_heading, the (member, heading) pairs and the blocks; distinct members; blocks whose open-row
-- heading is not the industry heading.
select cik, status, names_heading, count(*) as pairs, sum(blocks) as blocks, count(distinct member) as members,
    sum(open_row_heading_differs) as open_row_heading_differs
from read_csv('docs/i0_industry_subtotal_members.csv', types = {'cik': 'VARCHAR'})
group by all order by 1, 2, 3
