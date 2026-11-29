-- L11 part B: the 60 positions placed after corrections, one line each: printed row, issuer (origin, row), instrument, and the field read's
-- fair-value status on the context.
select right(p.cik, 4) as cik, p.report_date, p.row_index, p.issuer_origin as orig, p.issuer_row
    , left(p.issuer_text, 70) as issuer, left(p.instrument_text, 50) as instrument, fr.status as fv_status, fr.reason as fv_reason
from int_name_corrected_page_cell p
left join int_field_read fr on fr.accession = p.accession and fr.context_id = p.context_id and fr.field = 'fair_value'
order by 1, 2, 3
