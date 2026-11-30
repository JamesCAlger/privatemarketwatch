-- C12 parked minor (C4 re-review): the count of label-only revolver types, reported as 57, 61 and 63 in different places. Definition used
-- here: published positions of the read (int_text_class_read, is_published) whose instrument_type has status label_only and value
-- revolver, per fund and by the printed instrument text of the cell (the published instrument text of the name read). Also the same on
-- int_class_position (every position published after corrections, including the after-corrections entry point).
with r as (
    select r.cik, r.accession, r.context_id, n.value as cell_text
    from int_text_class_read r
    left join int_text_name_read n on n.accession = r.accession and n.context_id = r.context_id and n.part = 'instrument_text'
         and n.source = 'page'
    where r.is_published and r.field = 'instrument_type' and r.status = 'label_only' and r.value = 'revolver'
)
select 'read' as basis, cik, coalesce(cell_text, '(no page instrument)') as cell_text, count(*) as positions from r group by all
union all
select 'read_total', cik, '-', count(*) from r group by all
union all
select 'position_model', cik, '-', count(*) from int_class_position
where instrument_type = 'revolver' and instrument_type_status = 'label_only' group by all
order by 1, 2, 4 desc
