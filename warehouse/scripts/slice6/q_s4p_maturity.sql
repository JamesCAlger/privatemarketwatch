-- Slice 6 S4p: the printed maturity read (int_text_maturity_read) against the tagged maturity on published positions: per fund, the
-- read status, and whether the tagged date (int_field_normalised maturity_date, as filed before corrections) is present and equal to
-- the printed date. Read-only.
with pub as (select accession, context_id from int_row_corrected where is_published)
, tag as (select accession, context_id, value_date from int_field_normalised where field = 'maturity_date' and status = 'normalised')
select m.cik, m.status, count(*) as positions, count(t.value_date) as with_tag
     , count(*) filter (where t.value_date is not null and m.value_date is not null and t.value_date <> m.value_date) as page_tag_differ
     , count(*) filter (where t.value_date is not null and m.value_date is not null and t.value_date <> m.value_date
                         and not (m.precision <> 'day' and date_trunc('month', t.value_date) = date_trunc('month', m.value_date))) as differ_beyond_precision
from int_text_maturity_read m
semi join pub p on p.accession = m.accession and p.context_id = m.context_id
left join tag t on t.accession = m.accession and t.context_id = m.context_id
group by all order by all
