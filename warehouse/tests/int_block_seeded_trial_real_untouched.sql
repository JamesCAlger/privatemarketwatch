-- Totals slice T7 (2026-11-30). Error, ceiling 0: the seeded trial leaves the real models untouched, and it runs the
-- same code as int_block_check. (a) int_block_check has one row per int_block row; (b) the macro block_check run on
-- the UNTOUCHED membership and values of the seeded filings gives exactly int_block_check's rows for those filings
-- (EXCEPT ALL both ways, every column). A seeded error that leaked into the real models, or a trial path that differs
-- from the model's, returns rows.
with seeded as (select distinct accession from {{ ref('stg_totals_seeded_error') }})
, blocks as (select b.* from {{ ref('int_block') }} b semi join seeded s on s.accession = b.accession)
, scenarios as (select distinct '' as scenario_id, accession from blocks)
, members as (
    select '' as scenario_id, m.accession, m.row_index, m.schedule_seq, m.member_kind, m.member_context_id
        , m.member_row_index, m.member_schedule_seq, m.is_published
    from {{ ref('int_block_member') }} m semi join seeded s on s.accession = m.accession
)
, position_values as (
    select '' as scenario_id, v.accession, v.context_id, cast(v.value as decimal(38, 10)) as fv
    from {{ ref('int_field_corrected') }} v semi join seeded s on s.accession = v.accession
    where v.field = 'fair_value' and v.status in ('normalised', 'corrected')
)
, control as (
    select * exclude (scenario_id) from ({{ block_check('blocks', 'scenarios', 'members', 'position_values') }})
)
, real_rows as (
    -- rounding_only (owner ruling 2026-12-16) is added by int_block_check outside the macro, from two columns compared here
    select c.* exclude (rounding_only) from {{ ref('int_block_check') }} c semi join seeded s on s.accession = c.accession
)
select 'row counts differ' as problem, null as accession, null as row_index
from (select (select count(*) from {{ ref('int_block_check') }}) as a, (select count(*) from {{ ref('int_block') }}) as b)
where a <> b
union all
select 'only in the untouched run', accession, row_index from (select * from control except all select * from real_rows)
union all
select 'only in int_block_check', accession, row_index from (select * from real_rows except all select * from control)
