-- Slice I task I2 (6): int_position_heading after its body moved into macro position_heading: published positions with a
-- heading per fund and level, to compare with baseline section 1 (q_i0_1), and rows in total.
select p.cik, h.heading_level, count(distinct (h.accession, h.context_id)) as positions, count(*) as rows_
    , (select count(*) from int_position_heading) as all_rows
from int_position_heading h
join int_row_corrected p on p.accession = h.accession and p.context_id = h.context_id and p.is_published
group by all order by 1, 2
