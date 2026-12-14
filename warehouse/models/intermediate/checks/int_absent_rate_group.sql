-- Slice 6 S5 (2026-12-14; design note docs/s4_reasons_design.md Part C, owner rulings of 2026-12-14 in the slice 6 plan): every
-- drawn loan whose all-in rate (field interest_rate) or spread is ABSENT, in exactly one group: the first group whose condition
-- holds (seed absent_rate_group.rank within the field). One row per (accession, context_id, field). The groups that are ledger findings
-- (seed in_ledger) are listed in int_absent_rate_detail; the others say in the seed why not (C2a and C2b wait for slice 8, C4 is an
-- unresolved value already, D3 is a fixed-rate loan, D4 is the same rows as C3a).
--
-- Scope (design note C.1): published positions with asset_category LOAN, fair value above zero and cost zero or above (or none)
-- (int_reason_fact is_loan, is_drawn). An undrawn commitment lends nothing, so no rate accrues; equity and other classes carry no
-- loan coupon.
-- Conditions, all rate fields: the page facts of int_reason_fact. interest_rate (design note C.2), first that holds:
--   all_in_printed_read                the read holds an all-in rate
--   all_in_not_placed                  not on one printed row
--   all_in_printed_not_read            the row's ruled all-in cells are not blank
--   all_in_spread_unresolved           the spread is unresolved
--   all_in_spread_cell_blank           a spread is published and the table has a ruled all-in column
--   all_in_spread_header_unruled       a spread is published and an unruled header names an interest rate, coupon or all-in rate
--   all_in_spread_no_column            a spread is published
--   all_in_nothing_printed_nonaccrual  a ruled rate column, every ruled rate cell blank, on non-accrual
--   all_in_nothing_printed_accruing    the same, not on non-accrual
--   all_in_something_printed           a ruled rate column and something printed in it
--   all_in_no_rate_column              no ruled rate column
-- spread (design note C.3), first that holds:
--   spread_margin_printed_read         the read holds a margin
--   spread_not_placed                  not on one printed row
--   spread_reference_rate_no_margin    a reference rate is read or a code printed
--   spread_fixed_rate                  an all-in rate is published or read
--   spread_nothing_printed             every ruled rate cell blank
--   spread_other_text_printed          anything else
-- A fact is what our readers saw (int_reason_fact header). Reads the observation table, the facts and the seed: no production file,
-- value or id.
with value as (
    select o.accession, o.context_id, o.cik, o.report_date, o.field
    from {{ ref('int_observation_field') }} o
    where o.field in ('interest_rate', 'spread') and o.status_class = 'absent'
)

, spread_class as (
    select accession, context_id, status_class from {{ ref('int_observation_field') }} where field = 'spread'
)

, scoped as (
    select v.*, f.*  exclude (accession, context_id, cik, report_date), sc.status_class as spread_status_class
    from value v
    join {{ ref('int_reason_fact') }} f on f.accession = v.accession and f.context_id = v.context_id
    left join spread_class sc on sc.accession = v.accession and sc.context_id = v.context_id
    where f.is_loan and f.is_drawn
)

, grouped as (
    select
        *
        , case field
            when 'interest_rate' then case
                when all_in_rate_read is not null then 'all_in_printed_read'
                when not placed then 'all_in_not_placed'
                when not allin_cell_blank then 'all_in_printed_not_read'
                when spread_status_class = 'unresolved' then 'all_in_spread_unresolved'
                when spread_value is not null and allin_column_present then 'all_in_spread_cell_blank'
                when spread_value is not null and allin_header_unruled then 'all_in_spread_header_unruled'
                when spread_value is not null then 'all_in_spread_no_column'
                when rate_column_present and rate_cell_blank and nonaccrual_status = 'nonaccrual'
                    then 'all_in_nothing_printed_nonaccrual'
                when rate_column_present and rate_cell_blank then 'all_in_nothing_printed_accruing'
                when rate_column_present then 'all_in_something_printed'
                else 'all_in_no_rate_column'
              end
            else case
                when printed_spread is not null then 'spread_margin_printed_read'
                when not placed then 'spread_not_placed'
                when reference_rate is not null or code_printed then 'spread_reference_rate_no_margin'
                when interest_rate_value is not null or all_in_rate_read is not null then 'spread_fixed_rate'
                when rate_cell_blank then 'spread_nothing_printed'
                else 'spread_other_text_printed'
              end
          end as group_id
    from scoped
)

select
    g.accession
    , g.context_id
    , g.cik
    , g.report_date
    , g.field
    , g.group_id
    , s.rank
    , s.kind
    , s.version
    , s.in_ledger
    , g.nonaccrual_status
    , g.rate_text
    , g.fair_value
from grouped g
left join {{ ref('absent_rate_group') }} s on s.group_id = g.group_id and s.field = g.field
