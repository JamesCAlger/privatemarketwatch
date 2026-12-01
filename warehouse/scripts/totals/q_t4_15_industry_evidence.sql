-- T4: label_match rows of innermost kind industry in one filing (accession below), with the matched heading, its level
-- and the row's kinds; to see what sets the industry kind's level there. Read-only. Run from warehouse/.
select c.schedule_seq, c.row_index, c.printed_label, c.close_level, h.text as matched_heading, array_to_string(t.kinds, ',') as kinds
    , array_to_string(t.members, ',')[1:120] as members
from int_page_heading_close c
join int_page_heading_total t on t.accession = c.accession and t.row_index = c.row_index
left join int_page_heading h on h.accession = c.accession and h.row_index = c.matched_row_index
where c.accession = '0001838126-23-000080' and c.close_by = 'label_match' and c.innermost_kind = 'industry'
order by 1, 2
