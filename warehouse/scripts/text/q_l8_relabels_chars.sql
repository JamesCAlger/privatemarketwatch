-- Text slice L task L8: the 3 relabels whose corrected label does not start with the printed issuer (q_l8_relabels.sql): the characters
-- that differ. Printed issuer and corrected label compared as they are (case ignored) and with accents removed (strip_accents). Read-only.
select a.correction_id
    , regexp_extract(a.value_after, '^[^|]*', 0) as corrected_head
    , pg.issuer_text as printed_issuer
    , lower(trim(regexp_extract(a.value_after, '^[^|]*', 0))) = lower(pg.issuer_text) as equal_as_is
    , lower(strip_accents(trim(regexp_extract(a.value_after, '^[^|]*', 0)))) = lower(strip_accents(pg.issuer_text)) as equal_without_accents
    , list_transform(regexp_split_to_array(regexp_replace(pg.issuer_text, '[ -~]', '', 'g'), ''), x -> 'U+' || printf('%04X', unicode(x))) as printed_non_ascii
    , list_transform(regexp_split_to_array(regexp_replace(a.value_after, '[ -~]', '', 'g'), ''), x -> 'U+' || printf('%04X', unicode(x))) as corrected_non_ascii
from int_correction_application a
join int_page_name_cell pg on pg.accession = a.accession and pg.context_id = a.context_id
where a.correction_id in ('16bd9a13805e5605', 'ffcbe38145928bb2', 'e2862cf3def22466')
