-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true). Text slice F task F7: the footnote cases of the
-- fixture. Returns every expectation that does not hold and every status row with no expectation. The cases, fund 1's second
-- schedule (three positions) and the list printed under it:
--   (1) 'Loan was on non-accrual status ...' is printed on Upsilon Corp's row (c-41) and tagged to it: both routes, checked;
--       it is tagged to the row under the same issuer (c-42), which also carries the issuer's marker: both routes;
--       it is tagged to a row that prints no marker (c-40): the link exists with cause tag_without_marker, and gives NO
--       status (owner ruling 2026-12-11: a tag alone gives none); c-40 is in int_position_status_tag_only.
--   (2) 'Position is an unfunded commitment.' is tagged to nothing: c-41 has it by its marker only (untested); c-42 does NOT
--       get it from the issuer's row, because the rule says the note is about one position (about = position).
--   (3) 'Reserved.' is printed without a tag and linked to nothing.
--   (4) Commitment status (Task 5, 2026-12-17): c-41 prints the unfunded marker with no cost and a fair value above zero, so its status
--       is unclear (the filing does not show how much is drawn); c-42 prints no marker and has none.
--   Non-accrual, three-way: c-41, c-42 nonaccrual; c-40 and every other published position of the fund's two schedules accruing
--   with basis list_has_nonaccrual_note; a position whose table has no list after it is unknown (no_footnote_list).
-- Agreement on invented rows shows the rules run as stated; it says nothing about any fund's data.
{{ config(enabled=var('ci_fixture', false)) }}
with expected_status as (
    select * from (values
          ('c-41', 'nonaccrual', 'both', 'checked')
        , ('c-42', 'nonaccrual', 'both', 'checked')
        , ('c-41', 'unfunded', 'marker_only', 'untested')
    ) t(context_id, status_code, routes, grade)
)

, actual_status as (
    select context_id, status_code, routes, grade from {{ ref('int_position_status') }} where cik = '0000000001'
)

, status_diff as (
    select 'status' as what, coalesce(e.context_id, a.context_id) as context_id
        , coalesce(e.status_code, a.status_code) as detail
        , e.routes || ' ' || e.grade as expected, a.routes || ' ' || a.grade as actual
    from expected_status e
    full join actual_status a on a.context_id = e.context_id and a.status_code = e.status_code
    where e.routes is distinct from a.routes or e.grade is distinct from a.grade
)

, nonaccrual_diff as (
    select 'nonaccrual' as what, n.context_id
        , n.nonaccrual_status || ' ' || coalesce(n.accruing_basis, n.unknown_reason, '') as detail
        , case when n.context_id in ('c-41', 'c-42') then 'nonaccrual' else 'accruing or no_footnote_list' end as expected
        , n.nonaccrual_status as actual
    from {{ ref('int_position_nonaccrual') }} n
    where n.cik = '0000000001'
      and not (
           (n.context_id in ('c-41', 'c-42') and n.nonaccrual_status = 'nonaccrual' and not n.tag_only_nonaccrual)
        or (n.context_id not in ('c-41', 'c-42') and n.nonaccrual_status = 'accruing'
            and n.accruing_basis = 'list_has_nonaccrual_note' and n.tag_only_nonaccrual = (n.context_id = 'c-40'))
        or (n.nonaccrual_status = 'unknown' and n.unknown_reason = 'no_footnote_list'))
)

, cause_diff as (
    select 'cause' as what, e.context_id, e.footnote_key as detail, e.cause as expected, l.difference_cause as actual
    from (values ('c-40', 'fn-1', 'tag_without_marker'), ('c-41', 'fn-2', 'footnote_tags_reach_no_position')
               , ('c-42', 'fn-2', 'issuer_row_marker')) e(context_id, footnote_key, cause)
    left join {{ ref('int_position_footnote') }} l
        on l.cik = '0000000001' and l.context_id = e.context_id and l.footnote_key = e.footnote_key
    where l.difference_cause is distinct from e.cause
)

, commitment_diff as (
    select 'commitment_status' as what, e.context_id, 'status' as detail, e.expected, a.commitment_status as actual
    from (values ('c-41', 'unclear'), ('c-42', null)) e(context_id, expected)
    left join {{ ref('int_position_commitment_status') }} a on a.cik = '0000000001' and a.context_id = e.context_id
    where a.commitment_status is distinct from e.expected
)

, untagged as (
    select 'untagged' as what, null as context_id, 'block (3) Reserved.' as detail, '1 printed, 0 links' as expected
        , count(*) || ' printed' as actual
    from {{ ref('int_footnote_printed') }}
    where cik = '0000000001' and footnote_id is null and label = 3
    having count(*) <> 1
)

select * from status_diff
union all select * from nonaccrual_diff
union all select * from cause_diff
union all select * from untagged
union all select * from commitment_diff
