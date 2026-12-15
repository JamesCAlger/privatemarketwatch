-- Slice 6 S1: page date (q_s1_formats.sql parse, month -> last day) against the maturity held today, on every position
-- placed on one row (published and not), with the source of the held value (tag rule, correction) and the tagged read.
-- Part 1: counts per fund, basis, comparison. Part 2: the rows that differ.
with pos as (
    select accession, context_id, cik, report_date, row_index, table_index, is_published
    from main.int_page_position where placement_status = 'one_row'
), parsed as (
    select p.*, t.text
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(t.text), '%m/%d/%Y')::date
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(t.text), '%d/%m/%Y')::date) end as d
    from pos p
    join main.int_text_cell t
      on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
     and t.header_signature = 'maturitydate'
), j as (
    select x.*, f.value_date as held, f.status as held_status, f.reason as held_reason, f.correction_id
         , r.value_date as tag_date, r.status as tag_status
    from parsed x
    left join main.int_field_corrected f on f.accession = x.accession and f.context_id = x.context_id and f.field = 'maturity_date'
    left join main.int_field_read r on r.accession = x.accession and r.context_id = x.context_id and r.field = 'maturity_date'
)
select '1 counts' as part, cik, case when is_published then 'published' else 'unpublished' end as basis
     , case when held is null and tag_status = 'read' then 'tag read, nothing held'
            when held is null then 'held absent'
            when d is null then 'page not a date'
            when d = held then 'equal'
            when date_trunc('month', d) = date_trunc('month', held) then 'same month, day differs'
            else 'differ' end as cmp
     , coalesce(held_reason, '') as held_reason
     , count(*) as n, '' as accession, '' as context_id, '' as text, null::date as page, null::date as held_date
from j group by all
union all
select '2 differ', cik, case when is_published then 'published' else 'unpublished' end, 'differ', coalesce(held_reason, '')
     , 1, accession, context_id, text, d, held
from j where held is not null and d is not null and d <> held
order by 1, 2, 3, 4
