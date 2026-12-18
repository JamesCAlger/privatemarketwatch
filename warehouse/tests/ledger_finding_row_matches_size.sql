-- Slice 7 Part 2 Task 4: THIS TEST IS STRUCTURAL. Every row of ledger_finding_row names a finding of ledger_finding, and for every
-- finding sized on its rows (ledger_finding_size.size_basis 'rows') the distinct positions listed equal the size's positions.
-- Ceiling 0, error.
-- A fund-level check (macro check_draft_sources, fund_level true: concept_set_changed, equity_shares) sizes a finding by the detail's
-- positions column, written once per fund and date, not by rows; its detail rows carry no context, so it lists no rows (plan decision
-- 5). Its findings are therefore left out of the count comparison, and the third part checks they list none (2026-12-18: 28 fund-level
-- findings in the full build, every one sized 'rows' with positions and no row).
{%- set fund_level = [] %}
{%- for e in check_draft_sources() %}{% if e.fund_level %}{% do fund_level.append("'int_" ~ e.check ~ "_finding'") %}{% endif %}{% endfor %}
{#- an empty list would give "not in ()": a list of one empty name matches no check instead -#}
{%- set fund_level_list = fund_level | join(', ') if fund_level else "''" %}
select r.finding_id, 'row of a finding that is not produced' as problem
from {{ ref('ledger_finding_row') }} r
anti join {{ ref('ledger_finding') }} f on f.finding_id = r.finding_id
union all
select s.finding_id, 'positions ' || coalesce(cast(n.positions as varchar), '0') || ' listed, ' || cast(s.positions as varchar) || ' sized'
from {{ ref('ledger_finding_size') }} s
left join (select finding_id, count(distinct accession || '|' || context_id) as positions
           from {{ ref('ledger_finding_row') }} group by 1) n on n.finding_id = s.finding_id
where s.size_basis = 'rows' and s.positions is not null and coalesce(n.positions, 0) <> s.positions
  and s."check" not in ({{ fund_level_list }})
union all
select distinct r.finding_id, 'row of a fund-level finding'
from {{ ref('ledger_finding_row') }} r
where r."check" in ({{ fund_level_list }})
