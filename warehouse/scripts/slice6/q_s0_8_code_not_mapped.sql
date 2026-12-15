-- Slice 6 S0 item 8: published positions whose reference-rate code no fund rule maps, by fund and code, with whether
-- the global seed reference_rate_name knows the code and whether the printed-rate read holds a reference rate anyway.
select r.cik, r.code, count(*) as positions
     , count(*) filter (where t.reference_rate is not null) as text_read_has_reference
     , any_value(n.rate_name) as seed_maps_to
from main.int_text_reference_rate_read r
left join main.int_text_rate_read t using (accession, context_id)
left join main.reference_rate_name n on lower(n.printed_name) = lower(r.code)
where r.is_published and r.status = 'code_not_mapped'
group by all order by positions desc
