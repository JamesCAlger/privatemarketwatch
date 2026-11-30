-- T6 fix round 1: the blocks whose schedule identity fell back to the ordinal (schedule_identity_from = schedule_seq), by
-- fund, ordinal, status and printed label, with the schedule's printed title key (int_page_schedule) for reference; and the
-- block findings among them. Read-only. Run from warehouse/.
select c.cik, c.schedule_seq, c.status, coalesce(c.printed_label, '-')[1:50] as label, count(*) as blocks
    , count(distinct c.accession) as filings
    , string_agg(distinct coalesce(s.title_key, '-'), ' | ')[1:80] as title_keys
    , count(*) filter (where f.finding_id is not null) as findings
from int_block_check c
left join (select distinct accession, schedule_seq, title_key from int_page_schedule) s
    on s.accession = c.accession and s.schedule_seq = c.schedule_seq
left join int_block_finding f on f.finding_id = c.block_id
where c.schedule_identity_from = 'schedule_seq'
group by all
order by 1, 2, 3, 4
