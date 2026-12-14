-- Slice 6 S7 (2026-12-15): baseline_int_text_reference_rate_code_not_mapped re-measured at the final read (owner ruling after S0: the
-- finding is the positions with no reference rate in the final read). Per fund and code: the test's rows (published positions whose
-- rule-read reference-rate code no fund rule maps), those published on the final basis (int_observation), and those of them for which
-- the printed-rate read int_text_rate_read holds no reference rate. Read-only.
select r.cik, r.code, count(*) as test_rows
    , count(o.accession) as published_final
    , count(o.accession) filter (where t.reference_rate is null) as no_reference_rate_final
from main.int_text_reference_rate_read r
left join main.int_observation o on o.accession = r.accession and o.context_id = r.context_id
left join main.int_text_rate_read t on t.accession = r.accession and t.context_id = r.context_id
where r.is_published and r.status = 'code_not_mapped'
group by all
having count(o.accession) filter (where t.reference_rate is null) > 0 or count(*) <> count(o.accession)
order by 1, 2
