-- Slice 6 S5 industry rulings (2026-12-15): the ledger's unresolved-value findings on the industry fields, with their positions.
-- Read-only.
select f.finding_id, f.cik, f.field, f.reason_id, f.positions, f.example
from main.int_unresolved_value_finding f
where f.field in ('industry_text', 'industry_filled', 'gics_sector', 'gics_industry_group', 'gics_sub_industry')
order by f.field, f.cik, f.reason_id
