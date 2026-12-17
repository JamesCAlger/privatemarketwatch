-- Task 4 proposals: the counts of the two sides if the company key also dropped legal words (inc, llc, ltd, limited, corp, lp, s a r l, sas, dac,
-- the, units ...) and spaces (variant legal), and if in addition a name that is the start of the other, at a word boundary, counted as the same
-- (variant legal_prefix). The model's own key rule is NOT changed; this only measures. Rows are positions, company_filings distinct (filing, company).
create temp macro nk(x) as replace(trim(regexp_replace(regexp_replace(' ' || x || ' ', ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g'), ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')), ' ', '');
create temp table p as
select o.accession, o.context_id, o.cik, o.report_date, o.commitment_status, o.fair_value
    , nullif(trim(regexp_replace(regexp_replace(lower(o.issuer), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') as k0
    , coalesce(c.has_note, false) as has_note
from int_observation o
left join (select accession, context_id, bool_or(status_code = 'issuer_commitment') as has_note from int_position_status group by 1, 2) c
    on c.accession = o.accession and c.context_id = o.context_id
where o.accession in (select accession from int_commitment_company);
create temp table t as select accession, company_key as k0 from int_commitment_company;
create temp table v as
select 'model' as variant, p.*, p.k0 as k, p.k0 as tk from p
union all select 'legal', p.*, nk(p.k0), nk(p.k0) from p;
create temp table tv as
select 'model' as variant, accession, k0 as k from t
union all select 'legal', accession, nk(k0) from t
union all select 'legal_prefix', accession, nk(k0) from t;
create temp table v2 as
select * from v union all select 'legal_prefix', p.*, nk(p.k0), nk(p.k0) from p;
create temp table j as
select v2.*
    , exists (select 1 from tv where tv.variant = v2.variant and tv.accession = v2.accession
        and (tv.k = v2.k or (v2.variant = 'legal_prefix' and length(v2.k) >= 4 and length(tv.k) >= 4
            and (starts_with(tv.k, v2.k) or starts_with(v2.k, tv.k))))) as in_table
from v2;
create temp table j2 as
select *, bool_or(commitment_status is not null or has_note) over (partition by variant, accession, k) as company_marked from j;
select variant, cik, group_id, count(*) as positions, count(distinct accession || '|' || k) as company_filings
from (
    select variant, cik, 'marked_not_in_table' as group_id, accession, k from j2 where commitment_status is not null and not in_table
    union all
    select variant, cik, 'in_table_not_marked', accession, k from j2 where in_table and not company_marked
) group by 1, 2, 3 order by 3, 2, 1
