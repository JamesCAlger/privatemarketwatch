-- Slice 6 S10c (2026-12-15; plan "Owner rulings, 2026-12-14 night", S10c): one finding per open side observation, kind to_confirm.
-- A side observation is something seen while working on something else (ledger/side_observations.jsonl, written only by
-- ledger/record_observation.py). It is not a finding of a check: it waits for a confirming query (written by another agent than
-- the raiser) or a rejection with a reason. Its latest state decides (largest seq, the order of record): only to_confirm is here. A
-- confirmed observation leaves this source (it then needs a normal finding or a proposed check, which slice 6 does not build); a
-- rejected one leaves it too. Both stay in the store. Listed in macro ledger_finding_sources.
--
-- finding_id         the observation id (16 hex characters of sha256 over the raising line's date, raiser and text): stable
-- seen               observation_id only: the text is in the id, so a disposition holds for exactly this observation
-- positions, latest_report_date, fair_value_latest, fair_value_all   null: an unconfirmed observation has no reliable row count
--                    (ledger_finding_size gives size_null_reason 'not confirmed')
-- cik                as raised: a 10-digit CIK, several joined by ';', or none
-- Reads the store's staging only: no production file, value or id, and no value of the warehouse's own tables.
with latest as (
    select observation_id, state
    from {{ ref('stg_ledger_side_observation') }}
    qualify row_number() over (partition by observation_id order by seq desc nulls last, line_in_file desc) = 1
)

, raised as (
    select *
    from {{ ref('stg_ledger_side_observation') }}
    where state = 'to_confirm'
    qualify row_number() over (partition by observation_id order by seq nulls last, line_in_file) = 1
)

select
    r.observation_id as finding_id
    , r.cik
    , r.observation_id
    , 'to_confirm' as group_kind
    , r.at as raised_at
    , r.by_who as raised_by
    , r.rows_text
    , r.what
    , r.evidence
    , r.query as proposed_query
    , cast(null as bigint) as positions
    , cast(null as date) as latest_report_date
    , cast(null as double) as fair_value_latest
    , cast(null as double) as fair_value_all
from raised r
join latest l on l.observation_id = r.observation_id
where l.state = 'to_confirm'
