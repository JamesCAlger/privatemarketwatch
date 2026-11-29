-- Text slice L task L8 fix round 1: the rows for the owner block. Applied corrections (no reason class) where the page prints a value and the
-- correction is the label's spelling (the correction ends the filed label, case ignored) or differs from the page only in punctuation or
-- spacing. Label as filed, printed cell, corrected value, the correction's recorded reason. Read-only. 7 rows (instrument 6, issuer 1).
-- None agrees strictly with the label's PART (the label split keeps the issuer's tail in the instrument part of a label with no comma),
-- so none is `label_text_over_page` under the definition of owner ruling 30; they are the nearest class and are listed for the owner.
select a.field, a.correction_id, l.label_filed, r.value as printed_cell, a.value_after as corrected_value, substr(c.reason, 1, 220) as recorded_reason
from int_correction_application a
join stg_correction c using (correction_id)
join int_text_name_read r on r.accession = a.accession and r.context_id = a.context_id and r.level is null
    and r.part = case a.field when 'issuer_name' then 'issuer' else 'instrument_text' end
join int_label l on l.accession = a.accession and l.context_id = a.context_id
where a.step = 'text' and a.outcome = 'applied' and a.reason is null and r.source = 'page'
  and (lower(l.label_filed) like '%' || lower(a.value_after)
       or lower(regexp_replace(a.value_after, '[^A-Za-z0-9]', '', 'g')) = lower(regexp_replace(r.value, '[^A-Za-z0-9]', '', 'g')))
order by 1, 2
