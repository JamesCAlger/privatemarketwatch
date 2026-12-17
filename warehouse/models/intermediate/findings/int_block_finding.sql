-- Totals slice T6 (2026-11-30): the findings of the block reconciliation (int_block_check). One row per finding_id.
-- Every block that does not tie is a finding, explained or not (owner, 2026-11-30); all of them go to the ledger (T8).
-- Changed by the owner on 2026-12-16: a block off by rounding alone (1 or 2 printing units, see macro
-- block_rounding_only) raises no finding. A block off by more is a finding as before.
-- Nothing is corrected from a total and no difference is plugged.
--
-- finding_kind
--   block_not_tied        one per block of status not_tied
--   block_empty           one per block of status empty (an opening was decided, no member carries a counted value;
--                         none today)
--   block_partial         one per block of status partial (fix round 1: some members carry no counted value; none today)
--   layout_not_described  ONE per fund and layout over the blocks of status no_membership (owner answer 1), not one per
--                         block. Layout = (level, kinds, recognised_by, label_kind) of the block's aggregate
--                         (int_aggregate; kinds sorted, '-' when none, joined by '+'). It carries the block count, the
--                         filings and the period range, and a few example rows.
--
-- finding_id: the first 16 hex characters of md5 over stable parts only, never the accession, a row number or a count
-- (T5 ruling 1, owner answer 2: a re-filed quarter is the same finding when fund, period and block match):
--   block findings   int_block_check.block_id: md5('block' | cik | report_date | schedule_identity | block_key
--                    [ | id_label_key ]). Fix round 1 (controller ruling 19): the schedule is named by what it holds
--                    ('fund', or the JV's or subsidiary's entity member), not by its table ordinal, so a re-filing that
--                    adds or reorders schedules keeps the id; the label key enters only where two printed rows of one
--                    aggregate context would otherwise share an id. A label reworded in a re-filing still gives a new
--                    id (T8 may match a decision by its numbers). block_key is int_aggregate's (no accession).
--   layout findings  md5('layout' | cik | layout_key). No period: the finding stays one while the layout is undescribed;
--                    its numbers (blocks, filings, period range) change as quarters are added, which is what T8 compares.
-- tests/int_block_finding_ids_stable.sql recomputes the ids; the CI fixture compares the ids of two builds.
--
-- The numbers the finding saw are kept for T8 (a decision reopens when they change): filed_value, our_sum, difference,
-- difference_units, member_count; and the hints and member_context_ids of the block. Basis: printed (int_block_check).
with block_finding as (
    select
        block_id as finding_id
        , 'block_' || status as finding_kind
        , cik
        , report_date
        , report_date as first_report_date
        , report_date as last_report_date
        , schedule_seq
        , schedule_identity
        , block_key
        , label_key
        , id_label_key
        , cast(null as varchar) as layout_key
        , level
        , filing_role
        , 1 as blocks
        , [accession] as accessions
        , [accession || '|' || cast(row_index as varchar)] as example_rows
        , printed_label
        , membership_source
        , filed_value
        , our_sum
        , difference
        , printing_unit
        , difference_units
        , member_count
        , members_unpublished
        , hints
        , hint_rows
        , member_context_ids
    from {{ ref('int_block_check') }}
    -- owner ruling 2026-12-16: a not_tied block whose difference can be rounding alone raises no finding (macro
    -- block_rounding_only, computed here from the block's own numbers; int_block_check.rounding_only is the same test)
    where status in ('empty', 'partial')
       or (status = 'not_tied' and not {{ block_rounding_only('difference_units', 'member_count') }})
)

, no_membership as (
    select
        *
        , level || '|' || coalesce(array_to_string(list_sort(kinds), '+'), '-') || '|' || coalesce(recognised_by, '-')
            || '|' || label_kind as layout_key
    from {{ ref('int_block_check') }}
    where status = 'no_membership'
)

, layout_finding as (
    select
        left(md5('layout|' || cik || '|' || layout_key), 16) as finding_id
        , 'layout_not_described' as finding_kind
        , cik
        , cast(null as date) as report_date
        , min(report_date) as first_report_date
        , max(report_date) as last_report_date
        , cast(null as hugeint) as schedule_seq
        , cast(null as varchar) as schedule_identity
        , cast(null as varchar) as block_key
        , cast(null as varchar) as label_key
        , cast(null as varchar) as id_label_key
        , layout_key
        , any_value(level) as level
        , array_to_string(list_sort(list(distinct filing_role)), ',') as filing_role
        , count(*) as blocks
        , list_sort(list(distinct accession)) as accessions
        , array_slice(list(accession || '|' || cast(row_index as varchar) order by report_date desc, accession, row_index), 1, 5)
            as example_rows
        , min_by(printed_label, [cast(report_date as varchar), accession, cast(row_index as varchar)]) as printed_label
        , array_to_string(list_sort(list(distinct membership_source)), ',') as membership_source
        , cast(null as decimal(38, 10)) as filed_value
        , cast(null as decimal(38, 10)) as our_sum
        , cast(null as decimal(38, 10)) as difference
        , cast(null as double) as printing_unit
        , cast(null as double) as difference_units
        , cast(null as bigint) as member_count
        , cast(null as bigint) as members_unpublished
        , cast(null as varchar[]) as hints
        , cast(null as varchar[]) as hint_rows
        , cast(null as varchar[]) as member_context_ids
    from no_membership
    group by cik, layout_key
)

select * from block_finding
union all by name
select * from layout_finding
