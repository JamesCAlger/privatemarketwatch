-- C10 fix round 1 (item 5): the label-only instrument types where production holds no type (or has no row) and this layer holds one: which fund, quarter,
-- label text, and what production has.
select p.cik, p.report_date, p.accession, p.context_id, p.category, p.lien, p.instrument_type, p.prod_instrument_type as rolled_up
    , f.row_id is not null as has_production_row, f.instrument_type_as_read as production_type
    , l.identifier_label
from int_class_position_read p
left join fact_observation f on f.accession_number = p.accession and f.src_context_id = p.context_id and f.is_published
left join int_context_feature l on l.accession = p.accession and l.context_id = p.context_id
where p.instrument_type_status = 'label_only' and p.prod_instrument_type <> '(empty)' and coalesce(f.instrument_type_as_read, '') = ''
order by 1, 2
