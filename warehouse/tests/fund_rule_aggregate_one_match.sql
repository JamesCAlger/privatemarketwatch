-- No context is matched by two fund rules aggregate_without_term_fact (read-layer defects 1b, 2026-12-01; as
-- tests/fund_rule_position_one_match.sql for the position rule). int_source_row leaves such a row unresolved; this
-- test makes the overlap fail the build.
select accession, context_id, match_count
from {{ ref('int_role_fund_aggregate') }}
where match_count > 1
