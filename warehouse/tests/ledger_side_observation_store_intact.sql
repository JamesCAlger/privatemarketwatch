-- Slice 6 S10c (2026-12-15): the side-observations store is append-only and keeps its contract (ledger/README.md, "Side
-- observations"; the record script ledger/record_observation.py checks the same before every append). One row per problem: a line
-- whose hash is not recorded (added by hand), a recorded hash with no line (deleted), a line whose content no longer matches its
-- hash (edited in place), a hash on two lines or recorded twice, a line with other keys than the contract's, a state outside the
-- three, a state change that names no raised observation, and a confirmation by the raiser or without its query and count.
-- Ceiling 0, error.
with line as (select * from {{ ref('stg_ledger_side_observation') }})
, recorded as (select * from {{ ref('stg_ledger_side_observation_hash') }})
, raised as (select observation_id, by_who as raised_by from line where state = 'to_confirm')
select 'hash not recorded' as problem, line_id from line where seq is null
union all
select 'recorded hash has no line', r.line_id from recorded r where r.line_id not in (select line_id from line where line_id is not null)
union all
select 'content does not match its hash', line_id from line where content_hash is distinct from line_id
union all
select 'line_id on two lines', line_id from line group by line_id having count(*) > 1
union all
select 'hash recorded twice', line_id from recorded group by line_id having count(*) > 1
union all
select 'keys are not the contract''s', line_id from line
where line_keys <> ['at', 'by', 'cik', 'count', 'evidence', 'line_id', 'observation_id', 'query', 'reason', 'rows', 'state', 'what']
union all
select 'state outside the list', line_id from line where state is null or state not in ('to_confirm', 'confirmed', 'rejected')
union all
select 'state change names no raised observation', l.line_id from line l
where l.state in ('confirmed', 'rejected') and l.observation_id not in (select observation_id from raised)
union all
select 'confirmed by its raiser', l.line_id from line l join raised r on r.observation_id = l.observation_id
where l.state = 'confirmed' and l.by_who = r.raised_by
union all
select 'confirmation without query or count', line_id from line
where state = 'confirmed' and (coalesce(query, '') = '' or coalesce(try_cast(row_count as bigint), 0) < 1)
