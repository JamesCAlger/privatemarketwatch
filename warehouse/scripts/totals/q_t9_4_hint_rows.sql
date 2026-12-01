-- T9: forms of hint_rows on the 69 not_tied findings (what must be rewritten without context ids)
select regexp_replace(h, '[A-Za-z0-9_-]*[-_][A-Za-z0-9_-]+', '<ctx>', 'g') as form, count(*) n, any_value(h) example
from (select unnest(hint_rows) as h from int_block_finding where finding_kind = 'block_not_tied')
group by 1 order by 2 desc
