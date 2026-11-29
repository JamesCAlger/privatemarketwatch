-- Text slice L task L8 fix round 1: the applied name corrections where the page prints a value (read source page) and the correction
-- differs from it: the label's part (the read's other value), the correction, and whether the correction agrees with the label's part
-- (strictly) or only in other ways. Read-only. 37 rows expected (issuer 29, instrument 8).
select a.field, a.cik, a.correction_id, a.reason
    , r.value as page_value, r.other_value as label_part, a.value_after as corrected_value
    , a.value_after = r.other_value as equals_label_part
    , lower(regexp_replace(a.value_after, '[^A-Za-z0-9]', '', 'g')) = lower(regexp_replace(coalesce(r.other_value, ''), '[^A-Za-z0-9]', '', 'g')) as equals_label_loose
    , l.label_filed
from int_correction_application a
join int_text_name_read r on r.accession = a.accession and r.context_id = a.context_id and r.level is null
    and r.part = case a.field when 'issuer_name' then 'issuer' else 'instrument_text' end
left join int_label l on l.accession = a.accession and l.context_id = a.context_id
where a.step = 'text' and a.outcome = 'applied' and r.source = 'page'
order by 8 desc, 2, 1, 3
