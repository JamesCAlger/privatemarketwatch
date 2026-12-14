-- Slice 6 S8 (2026-12-15; plan S8, spec 2.6): every ledger finding has exactly one row in ledger_finding_size, and every size row is a
-- ledger finding. Also: a size row with no fair value names why (size_null_reason), and a row with a reason has no fair value; every
-- entry of macro ledger_finding_sources declares size or size_model. One row per problem. Error.
with f as (select finding_id from {{ ref('ledger_finding') }})
, s as (select finding_id, count(*) as n from {{ ref('ledger_finding_size') }} group by 1)
select 'finding without exactly one size row' as problem, f.finding_id
from f left join s on s.finding_id = f.finding_id
where coalesce(s.n, 0) <> 1
union all
select 'size row for no finding', s.finding_id
from s where s.finding_id not in (select finding_id from f)
union all
select 'no fair value and no reason, or both', finding_id
from {{ ref('ledger_finding_size') }}
where (fair_value_latest is null) <> (size_null_reason is not null)
{%- for e in ledger_finding_sources() %}
{%- if not e.get('size') and not e.get('size_model') %}
union all
select 'source entry with no size or size_model', '{{ e.check }}'
{%- endif %}
{%- endfor %}
