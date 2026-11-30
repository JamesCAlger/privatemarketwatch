-- Final fix wave: small re-measurements. (1) label_only types per fund (ruling 49 expects 85 -> 84); (2) positions published with an equity
-- category and type bond_or_note (minor M6); (3) class corrections to an asset category on a structured category that the read reproduces
-- (minor M7); (4) BCRED category compared share (minor M4).
select 'label_only_type' as what, cik, count(*) as n from int_class_position where instrument_type_status = 'label_only' group by all
union all
select 'equity_with_bond_or_note', p.cik, count(*) from int_class_position p join class_category c on c.value = p.category
where c.family = 'equity' and p.instrument_type = 'bond_or_note' group by all
union all
select 'structured_reproduced_' || k.value_typed, k.cik, count(*) from int_correction_class k join class_category c on c.value = k.read_category
where k.field = 'asset_category' and c.family = 'structured' and k.outcome_key = 'no_op|reproduced_by_read' group by all
union all
select 'royalty_type_' || coalesce(p.instrument_type, '(none)') || '_' || p.instrument_type_status, p.cik, count(*) from int_class_position p
join int_text_name_read n on n.accession = p.accession and n.context_id = p.context_id and n.part = 'instrument_text' and n.source = 'page'
where lower(n.value) = 'royalty equity' group by all
order by 1, 2
