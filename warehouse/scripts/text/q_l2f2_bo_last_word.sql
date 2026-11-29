-- Text slice L task L2 fix round 2: the last word of every Blue Owl instrument text cut by the comma rule (all contexts), with counts. Read-only.
select w || ' : ' || n as r from (
    select lower(regexp_extract(trim(p.text), '([^\s]+)$', 1)) as w, count(*) as n
    from int_label_part p join int_label_read r using (accession, context_id)
    where p.part = 'instrument_text' and r.cik like '%2554' and r.report_date <= '2026-03-31'
    group by 1) order by n desc
