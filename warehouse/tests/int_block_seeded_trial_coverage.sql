-- Totals slice T7 (2026-11-30). Error, ceiling 0: the seeded set on the real filings covers what the brief asks: at
-- least 20 cases, at least three funds, every kind (drop, duplicate, change, move) at least four times, and among the
-- changes one by a factor of 1,000, one of 1 or 2 printing units and one large (more than 1,000 units). Off in the CI
-- fixture, whose invented set has one case of each kind (ci/README.md).
{{ config(enabled=not var('ci_fixture', false)) }}
with s as (select * from {{ ref('stg_totals_seeded_error') }})
, t as (select * from {{ ref('int_block_seeded_trial') }} where in_expected)
select 'fewer than 20 cases' as problem from s having count(*) < 20
union all
select 'fewer than 3 funds' from s having count(distinct cik) < 3
union all
select 'kind ' || k || ' fewer than 4 times'
from (values ('drop'), ('duplicate'), ('change'), ('move')) v(k)
where (select count(*) from s where s.kind = v.k) < 4
union all
select 'no change by a factor of 1000' where not exists (select 1 from s where kind = 'change' and factor = 1000)
union all
select 'no change of 1 or 2 printing units'
where not exists (select 1 from t where kind = 'change' and abs(expected_difference_units) between 1 and 2)
union all
select 'no large change' where not exists (select 1 from t where kind = 'change' and abs(expected_difference_units) > 1000
    and factor = 1)
