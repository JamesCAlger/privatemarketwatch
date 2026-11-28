-- Text slice L final fix wave (2026-11-28): copied from the final review's query b2b_ares_ordinal.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
-- Ruling 17(b), strict: a comma, white space, then a digit followed by a letter (1st, 2nd, 2L, 1L) in an Ares comma-format label
select o.is_published, o.outcome, o.unparsed_reason, count(*) n, count(distinct r.core) labels, min(r.core) ex1, max(r.core) ex2
from int_label_read r join int_label_outcome o using (accession, context_id)
where r.cik='0001287750' and not contains(r.core, '|')
  and regexp_matches(r.core, ',\s+\d+(?:st|nd|rd|th|l)\b', 'i')
group by all
union all
select o.is_published, o.outcome, 'ALL_NO_FIT_PUBLISHED_EXAMPLES', count(*), count(distinct r.core), min(r.core), max(r.core)
from int_label_read r join int_label_outcome o using (accession, context_id)
where r.cik='0001287750' and o.outcome='unparsed' and o.is_published group by all
