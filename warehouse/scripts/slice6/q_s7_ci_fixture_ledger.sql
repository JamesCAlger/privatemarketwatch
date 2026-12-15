-- Slice 6 S7 (2026-12-15): in a CI fixture work folder's ci.duckdb, the ledger findings of the two new sources and of the older
-- sources, with their state and size, to set the fixture's expected ledger (tests/ci_fixture_expected_ledger.sql). Read-only.
select f.finding_id, f."check", s.state, z.size_basis, z.positions, z.fair_value_latest, f.summary
from main.ledger_finding f
left join main.ledger_state s on s.finding_id = f.finding_id
left join main.ledger_finding_size z on z.finding_id = f.finding_id
where f."check" in ('int_label_unparsed_finding', 'int_reference_rate_unread_finding')
order by 1
