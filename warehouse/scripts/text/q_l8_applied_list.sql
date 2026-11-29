-- Text slice L task L8 (2026-11-28): every name correction that is APPLIED (the read does not reproduce it), with the label as filed,
-- the printed cell(s) of the page, the read value and the corrected value, so a person can look at each one. 78 rows (issuer 37,
-- instrument 41). page_status: page_differs (the page has a value and the corrected one differs), page_silent_label_read (no page
-- value, the read is the label's), page_silent_no_read (no page value and no label value: the correction supplies the name),
-- not_published (the context is not a published position, so no page row is read). Read-only.
select a.field, a.store, a.cik, a.correction_id, a.accession, a.context_id
    , n.difference_kind
    , n.read_source
    , case when pg.accession is null then 'not_published'
           when n.read_source = 'page' then 'page_differs'
           when n.read_source = 'label' then 'page_silent_label_read'
           else 'page_silent_no_read' end as page_status
    , l.label_filed
    , case a.field when 'issuer_name' then pg.issuer_text else coalesce(pg.instrument_text, pg.cell_instrument_tail) end as printed_cell
    , n.value_before as read_value
    , n.value_after as corrected_value
    , substr(c.reason, 1, 160) as correction_reason
from int_correction_application a
join int_correction_name n on n.correction_id = a.correction_id and n.accession = a.accession and n.context_id = a.context_id
join stg_correction c on c.correction_id = a.correction_id
left join int_label l on l.accession = a.accession and l.context_id = a.context_id
left join int_page_name_cell pg on pg.accession = a.accession and pg.context_id = a.context_id
where a.step = 'text' and a.outcome = 'applied'
order by a.cik, a.field, a.store, a.correction_id
