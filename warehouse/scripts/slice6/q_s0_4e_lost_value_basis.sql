-- Slice 6 S0 item 4e (basis): how many published observations pair with a published observation of the same
-- position on the fund's prior report date, and how many observation rows match a warehouse row at all.
with obs as (
    select o.cik, o.report_date, o.position_id, o.accession_number as accession, o.src_context_id as context_id
    from main.fact_observation o where o.is_published and o.position_id is not null
), d as (select distinct cik, report_date from obs)
, seq as (select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prior_date from d)
select n.cik, count(*) as obs_published
     , count(*) filter (where exists (select 1 from main.int_row_corrected r where r.accession = n.accession and r.context_id = n.context_id)) as matched_wh_row
     , count(*) filter (where exists (select 1 from obs p join seq s on s.cik = p.cik and s.prior_date = p.report_date
                                      where p.cik = n.cik and p.position_id = n.position_id and s.report_date = n.report_date)) as has_prior
from obs n group by all order by 1
