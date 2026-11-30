-- C12 final counts, table 1: positions published after corrections (int_class_position) per fund and read_by, and per fund and published
-- category (the read's own category, before the roll-up). One statement; part 'read_by' then part 'category'.
select 'read_by' as part, cik, read_by as k, count(*) as positions from int_class_position group by all
union all
select 'category', cik, coalesce(category, '(none)'), count(*) from int_class_position group by all
union all
select 'total', cik, '-', count(*) from int_class_position group by all
order by 1, 2, 4 desc
