-- Text slice L task L2 fix round 1: the instrument texts Blue Owl's comma rule cuts today, grouped by their first three words (core text). Read-only.
select k || ' : ' || n as r from (
    select lower(array_to_string(list_slice(string_split(trim(p.text), ' '), 1, 3), ' ')) as k, count(*) as n
    from int_label_part p join int_label_read r using (accession, context_id)
    where p.part = 'instrument_text' and r.cik like '%2554' and r.report_date <= '2026-03-31'
    group by 1) order by n desc
