-- Totals slice T5: every layout rule names fitted filings of its own fund (filings of that cik in int_page_table) and
-- decides at least one block in them (it opens one: int_block.open_rule_id; or adds members to one: add_rule_ids). A rule
-- that decides nothing where it was written is dead. Whether fitted_from holds only FITTED filings is checked by pytest
-- test_block_layout_rules against scripts/totals/holdout_2026-11-30.csv. Error, ceiling 0.
with fitted as (
    select r.rule_id, r.cik, unnest(r.fitted_from) as accession from {{ ref('int_block_layout_rule') }} r
)
, filing as (select distinct cik, accession from {{ ref('int_page_table') }})
select f.rule_id, f.cik, f.accession, 'fitted filing is not a filing of the fund' as problem
from fitted f anti join filing x on x.cik = f.cik and x.accession = f.accession
union all
select r.rule_id, r.cik, null, 'rule decides no block in its fitted filings'
from {{ ref('int_block_layout_rule') }} r
where not exists (
    select 1 from {{ ref('int_block') }} b
    where list_contains(r.fitted_from, b.accession)
      and (b.open_rule_id = r.rule_id or list_contains(coalesce(b.add_rule_ids, []::varchar[]), r.rule_id)))
