-- L11 fix round 1 (ruling 38): read rows (before, snapshot of 31c565f8) of published positions whose label is unparsed, by fund, part, status.
select right(r.cik,4) as cik, r.part, r.status, r.difference_kind, count(*) as n
from read_parquet('../scratch/2026-11-29_l11f/int_text_name_read_before.parquet') r
join read_parquet('../scratch/2026-11-29_l11f/int_label_outcome_before.parquet') o using (accession, context_id)
where o.outcome = 'unparsed' and r.is_published and r.part in ('issuer', 'instrument_text') and r.level is null
group by all order by 1, 2, 3, 4
