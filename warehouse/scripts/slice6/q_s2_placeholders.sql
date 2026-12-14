-- Slice 6: (1) the published position whose non-accrual status is unknown, with its reason; (2) the rate kind
-- placeholder "unresolved" by the status and reason of the all-in rate on the same position.
select 'nonaccrual unknown' as what, n.cik, cast(n.report_date as varchar) as k1, n.unknown_reason as k2, n.routes as k3
     , left(x.identifier_label, 70) as k4, 1 as n
from main.int_position_nonaccrual n join main.int_row_corrected r using (accession, context_id)
join main.int_context_feature x using (accession, context_id)
where r.is_published and n.nonaccrual_status = 'unknown'
union all
select 'rate kind unresolved', null, k.status, r.status, r.reason, null, count(*)
from main.int_observation_field k
join main.int_observation_field r on r.accession = k.accession and r.context_id = k.context_id and r.field = 'interest_rate'
where k.field = 'interest_rate_kind' and k.value = 'unresolved'
group by all order by 1, 7 desc
