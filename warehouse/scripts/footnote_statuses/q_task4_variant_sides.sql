-- Fix round 1, point 2: marked_not_in_table under the strict key (the model) and under a narrower variant, per fund. Plus findings (one per fund,
-- report date and group) of the other two groups under the strict key. No temp tables; run with scripts/slice5/run_sql_db.py.
-- Variant: a marked position counts as listed when its key equals a table key, or the two are equal after a leading 'the' and these words at the
-- END of the name (repeatable) are dropped, and spaces are dropped: inc, incorporated, llc, ltd, limited, corp, corporation, lp, l p, plc,
-- s a r l, s r l, sarl, sas. Only the marked_not_in_table side is measured with it.
with pos as (
    select o.accession, o.context_id, o.cik, o.report_date, o.commitment_status
        , nullif(trim(regexp_replace(regexp_replace(lower(o.issuer), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') as k
    from int_observation o where o.commitment_status is not null and o.accession in (select accession from int_commitment_company)
)
, p2 as (select *, replace(regexp_replace(regexp_replace(k, '^the ', ''), '( (inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas))+$', ''), ' ', '') as vk from pos)
, t as (select accession, company_key as k, replace(regexp_replace(regexp_replace(company_key, '^the ', ''), '( (inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas))+$', ''), ' ', '') as vk from int_commitment_company)
, flagged as (
    select p2.*
        , exists (select 1 from t where t.accession = p2.accession and t.k = p2.k) as strict_listed
        , exists (select 1 from t where t.accession = p2.accession and (t.k = p2.k or t.vk = p2.vk)) as variant_listed
    from p2
)
select cik, 'marked_not_in_table' as group_id, 'strict' as key_rule
    , count(*) filter (where not strict_listed) as positions
    , count(distinct accession || '|' || k) filter (where not strict_listed) as company_filings
    , count(distinct report_date) filter (where not strict_listed) as findings
from flagged group by 1
union all
select cik, 'marked_not_in_table', 'variant'
    , count(*) filter (where not variant_listed), count(distinct accession || '|' || k) filter (where not variant_listed)
    , count(distinct report_date) filter (where not variant_listed)
from flagged group by 1
union all
select cik, group_id, 'strict', count(*), count(distinct accession || '|' || company_key), count(distinct report_date)
from int_commitment_table_detail where group_id in ('in_table_not_marked', 'undrawn_note_positive_value') group by 1, 2
order by 2, 1, 3
