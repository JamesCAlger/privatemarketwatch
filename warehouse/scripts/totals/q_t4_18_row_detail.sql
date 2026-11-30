-- T4: the closing rows of one filing in a row window (accession and window below): close rule, level, kinds, members,
-- printed value. Used for the two label reads of one fund that lost their heading (rows 1830 to 1850). Read-only. Run
-- from warehouse/.
select c.row_index, c.close_by, c.close_level, c.innermost_kind, array_to_string(t.kinds, ',') as kinds
    , array_to_string(t.members, ',') as members, c.printed_label
from int_page_heading_close c
join int_page_heading_total t on t.accession = c.accession and t.row_index = c.row_index
where c.accession = '0001193125-25-277723' and c.row_index between 1800 and 1850
order by 1
