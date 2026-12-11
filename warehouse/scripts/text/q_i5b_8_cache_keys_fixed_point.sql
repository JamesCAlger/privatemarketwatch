-- Slice I task I5b: the cache keys under the SQL key. A key production's normalisation wrote is already normalised, so the SQL
-- key of a cache key should be the key itself, except where Python's three passes stopped before the last legal word (four
-- or more legal words in a row) or its final rstrip uncovered one ('foo inc.,' gives 'foo inc'). Per source: keys, keys the
-- SQL key leaves unchanged, and examples of the others. A key the SQL changes for another reason would show the SQL removing
-- what Python keeps. Run through dbt show (the query calls the macro):
--   .venv/Scripts/dbt.exe show --profiles-dir . --no-version-check --inline "$(cat scripts/text/q_i5b_8_cache_keys_fixed_point.sql)"
with k as (
    select source, company_name_norm as ck, {{ company_name_key('company_name_norm') }} as sk from {{ ref('stg_company_gics') }}
)
select source, count(*) as keys
    , count(*) filter (where sk is not distinct from ck) as unchanged
    , count(*) filter (where sk is distinct from ck) as changed
    , string_agg(ck || ' => ' || coalesce(sk, '<null>'), ' || ') filter (where sk is distinct from ck and rn <= 6) as examples
from (select *, row_number() over (partition by source, sk is distinct from ck order by hash(ck)) as rn from k)
group by rollup (source) order by keys desc
