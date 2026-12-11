-- Statuses the filer's tag alone would give and the warehouse does not (text slice F, owner ruling 2026-12-11). One row per
-- (accession, context_id, status_code): a published position the filer tags to a status footnote whose number is NOT printed
-- on the position's row, though it is printed on other rows.
-- Not a status. It is the list of what the ruling leaves out, kept so that it can be counted and looked at: a tag with no
-- marker is either a tagging slip of the filer (what the rows read on 2026-12-10 showed) or a marker the filer forgot to
-- print. Production reads tags and so carries these as statuses (cmp_nonaccrual cause tag_without_marker).
select
    l.accession
    , l.context_id
    , u.status_code
    , l.cik
    , l.report_date
    , list(distinct l.footnote_key order by l.footnote_key) as footnote_keys
    , any_value(l.difference_cause) as difference_cause
from {{ ref('int_position_footnote') }} l
join {{ ref('int_footnote_class') }} c
    on c.accession = l.accession and c.footnote_key = l.footnote_key
    and c.class_status = 'classified' and c.scope = 'marked_positions'
, unnest(c.statuses) as u (status_code)
where l.routes = 'tag_only' and l.difference_cause is distinct from 'footnote_of_another_list'
  and not exists (
        select 1 from {{ ref('int_position_status') }} s
        where s.accession = l.accession and s.context_id = l.context_id and s.status_code = u.status_code)
group by 1, 2, 3, 4, 5
