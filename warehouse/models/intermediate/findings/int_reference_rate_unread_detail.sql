-- Slice 6 S7 (2026-12-15; owner ruling after S0: "reference_rate_code_not_mapped (43,437) is not a finding as it stands ... the finding
-- is the 12"): the former warning test baseline_int_text_reference_rate_code_not_mapped, rewritten as the owner ruled. It counted the
-- published positions whose rule-read reference-rate code no fund rule maps (int_text_reference_rate_read status code_not_mapped), an
-- earlier reader that the printed-rate read int_text_rate_read replaced. One row per such position, published on the final table
-- (int_observation), for which the final read int_text_rate_read holds no reference rate. 12 at the start, all of one fund ("Equity
-- plus" 5, "N" 4, "Variable" 2, "NIBOR" 1; scripts/slice6/q_s7_refrate_final.sql).
--   group_id    code_not_mapped_no_reference_rate (seed check_group, check reference_rate_unread)
--   code        the printed code the earlier reader found
--   fair_value  the warehouse's own final fair value of the position (int_observation), for the finding's size
-- Reads the two reference-rate reads and int_observation: no production file, value or id.
select
    r.accession
    , r.context_id
    , r.cik
    , r.report_date
    , 'code_not_mapped_no_reference_rate' as group_id
    , r.code
    , o.fair_value
    , 'code "' || coalesce(r.code, '') || '" | ' || coalesce(o.issuer, '') || ' | ' || r.accession || ' ' || r.context_id as example
from {{ ref('int_text_reference_rate_read') }} r
join {{ ref('int_observation') }} o on o.accession = r.accession and o.context_id = r.context_id
left join {{ ref('int_text_rate_read') }} t on t.accession = r.accession and t.context_id = r.context_id
where r.is_published
  and r.status = 'code_not_mapped'
  and t.reference_rate is null
