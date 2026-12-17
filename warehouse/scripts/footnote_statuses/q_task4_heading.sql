-- Task 4 step 3c: the positions whose commitment status comes from a commitments heading (basis commitment_heading), and what they do to the two
-- sides. basis is read from int_position_commitment_status (ad hoc; the detail model does not read it).
select s.cik, count(*) as heading_positions, count(distinct s.accession) as filings, count(distinct s.report_date) as quarters
    , round(sum(o.fair_value) / 1e6, 1) as fair_value_m
    , count(*) filter (where d.context_id is not null) as in_marked_not_in_table
from int_position_commitment_status s
join int_observation o on o.accession = s.accession and o.context_id = s.context_id
left join int_commitment_table_detail d on d.accession = s.accession and d.context_id = s.context_id and d.group_id = 'marked_not_in_table'
where s.basis = 'commitment_heading' group by 1;
-- in_table_not_marked for those filings, as the model gives it and if heading marks did not count as marks
create temp table hp as
select o.accession, o.context_id
    , nullif(trim(regexp_replace(regexp_replace(lower(o.issuer), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') as k
    , o.commitment_status is not null as marked, s.basis = 'commitment_heading' as heading
    , coalesce(c.has_note, false) as has_note
from int_observation o
join int_position_commitment_status s on s.accession = o.accession and s.context_id = o.context_id
left join (select accession, context_id, bool_or(status_code = 'issuer_commitment') as has_note from int_position_status group by 1, 2) c
    on c.accession = o.accession and c.context_id = o.context_id
where o.accession in (select accession from int_position_commitment_status where basis = 'commitment_heading');
select 'with heading marks' as variant, count(*) as positions, count(distinct x.accession || '|' || k) as company_filings
from (select h.*, bool_or(marked or has_note) over (partition by accession, k) as cm from hp h) x
join int_commitment_company c on c.accession = x.accession and c.company_key = x.k where not cm
union all
select 'heading marks ignored', count(*), count(distinct x.accession || '|' || k)
from (select h.*, bool_or((marked and not coalesce(heading, false)) or has_note) over (partition by accession, k) as cm from hp h) x
join int_commitment_company c on c.accession = x.accession and c.company_key = x.k where not cm
