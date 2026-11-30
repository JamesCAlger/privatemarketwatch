-- T4: the label_match rows whose matched heading level differs from the level member evidence gives their innermost kind
-- in the same schedule, and the kind levels the two evidence sources give per fund. Read-only. Run from warehouse/.
with c as (select * from int_page_heading_close)
, h as (select accession, row_index, level, text from int_page_heading)
select c.cik, c.innermost_kind, c.accession, c.row_index, c.printed_label, c.close_level, hh.text as matched_heading
    , array_to_string(t.kinds, ',') as kinds
from c
join int_page_heading_total t on t.accession = c.accession and t.row_index = c.row_index
left join h hh on hh.accession = c.accession and hh.row_index = c.matched_row_index
where c.close_by = 'label_match' and c.innermost_kind = 'issuer'
order by 1, 3, 4
