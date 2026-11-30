-- Final fix wave (ruling 45): how much of the published class rests on ONE printed source, per fund and field (int_class_position, every
-- position published after corrections). single = one_source + refined + label_only (for refined the published child rests on the cell
-- alone; refined is agreement at the family level only); checked = agree (two page sources state the same value; grade checked);
-- contested = differ. Denominator: positions where the field has a published value (status not no_value / not_compared).
with s as (
    select cik, 'category' as field, category_status as status from int_class_position
    union all select cik, 'lien', lien_status from int_class_position
    union all select cik, 'instrument_type', instrument_type_status from int_class_position
)
select cik, field,
    count(*) filter (where status not in ('no_value', 'not_compared')) as with_value,
    count(*) filter (where status in ('one_source', 'refined', 'label_only')) as single,
    count(*) filter (where status = 'refined') as of_which_refined,
    count(*) filter (where status = 'agree') as checked,
    count(*) filter (where status = 'differ') as contested,
    round(100.0 * count(*) filter (where status in ('one_source', 'refined', 'label_only'))
          / nullif(count(*) filter (where status not in ('no_value', 'not_compared')), 0), 1) as single_pct,
    round(100.0 * count(*) filter (where status = 'agree') / nullif(count(*) filter (where status not in ('no_value', 'not_compared')), 0), 1) as checked_pct
from s group by rollup (field, cik) order by field, cik
