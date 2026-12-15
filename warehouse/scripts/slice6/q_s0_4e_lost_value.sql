-- Slice 6 S0 item 4e: lost values. A position (production's position_id, the only identity until slice 9) that is
-- published on two consecutive report dates of its fund, where the warehouse held a value for a field on the earlier
-- date and holds none on the later one. Per fund and field: positions, and the later date's status mix.
with obs as (
    select o.cik, o.report_date, o.position_id, o.accession_number as accession, o.src_context_id as context_id
    from main.fact_observation o where o.is_published and o.position_id is not null
), d as (select distinct cik, report_date from obs)
, seq as (select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prior_date from d)
, val as (
    select accession, context_id, field, value is not null or value_date is not null as has_value, status, reason
    from main.int_field_corrected
), pair as (
    select n.cik, n.report_date, n.position_id, vp.field, vn.status as status_now, vn.reason as reason_now
    from obs n
    join seq s on s.cik = n.cik and s.report_date = n.report_date
    join obs p on p.cik = n.cik and p.position_id = n.position_id and p.report_date = s.prior_date
    join val vp on vp.accession = p.accession and vp.context_id = p.context_id and vp.has_value
    join val vn on vn.accession = n.accession and vn.context_id = n.context_id and vn.field = vp.field and not vn.has_value
)
select cik, field, count(*) as lost, count(distinct report_date) as dates
     , string_agg(distinct status_now || ':' || coalesce(reason_now, ''), ', ') as status_now
from pair group by all order by 1, lost desc
