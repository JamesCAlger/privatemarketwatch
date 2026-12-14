-- Slice 6 S5 industry rulings (2026-12-15): published positions by fund, read status, kind of non-industry heading and where
-- industry_filled came from (printed, issuer_same_filing, issuer_other_filing, or empty with its reason). Run before and after the
-- build. Read-only.
select cik, status, coalesce(not_industry_kind, '-') as not_industry_kind
     , coalesce(industry_fill_source, '(empty)') as fill_source
     , coalesce(fill_empty_reason, '-') as fill_empty_reason
     , count(*) as positions
     , count(fill_from_accession) as with_fill_from_accession
from main.int_industry_read
where industry_fill_source is distinct from 'printed'
group by all
order by cik, status, not_industry_kind, fill_source, fill_empty_reason
