-- Text slice L task L4: positions whose nearest issuer cell above is on a heading row (no tagged facts): refused, no page
-- issuer (reason carry_from_heading). The 4 positions the first measurement (q_l0_page_split_summary.sql) carried from a
-- heading. Read-only.
select right(n.cik, 4) as fund, n.report_date, n.context_id, n.row_index, n.refused_carry_row, n.refused_carry_text
    , r.label as label
from int_page_name_cell n
join int_label r using (accession, context_id)
where n.issuer_reason = 'carry_from_heading'
order by 1, 2, 4
