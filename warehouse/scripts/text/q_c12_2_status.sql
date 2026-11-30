-- C12 final counts, table 2: status of category, lien and instrument type per fund, on every position published after corrections
-- (int_class_position: the read's status for read-side positions, the after-corrections entry point's for the others).
select 'category' as field, cik, category_status as status, count(*) as positions from int_class_position group by all
union all
select 'lien', cik, lien_status, count(*) from int_class_position group by all
union all
select 'instrument_type', cik, instrument_type_status, count(*) from int_class_position group by all
order by 1, 2, 3
