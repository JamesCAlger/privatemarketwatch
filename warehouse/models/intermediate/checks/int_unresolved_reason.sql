-- Slice 6 S4 (2026-12-14; spec 2.3, design note docs/s4_reasons_design.md B.3 as amended by the owner's rulings in the slice 6 plan):
-- every unresolved value of int_observation_field (status_class unresolved) gets exactly one reason: of the reasons whose condition
-- holds and whose field scope (seed unresolved_reason.fields) holds the value's field, the one with the lowest rank; else unexplained.
-- One row per (accession, context_id, field). The order is data (seed unresolved_reason.rank, unique); the conditions are the code
-- below, one line per reason id. A reason is code: an agent may propose one, the owner approves it; each has a unit test with a row
-- that fits and a row that must not (unit tests int_unresolved_reason_fits and int_unresolved_reason_must_not_fit).
--
-- The reader's own reasons pass through first (ranks 1 to 6, and 33 to 35 for the spread rule's reasons); the other reasons split
-- the reader's coarse reason text_not_read and hold only on a value with that reason. Facts come from int_reason_fact.
--   reasons_holding  every reason whose condition and field scope hold, lowest rank first (the first is the reason)
--   reason_id, rank, kind, version, in_ledger  from the seed; in_ledger false: owner_rule_pending (its rows are carried by
--                    int_owner_rule_pending_finding) and margin_reading_no_all_in (owner 2026-12-14: a slice 8 item). Since
--                    2026-12-15 margin_reading_no_all_in holds no unresolved value: int_rate_margin_reading_absent sets those rates
--                    absent. Its condition line stays, so a row the reading rule leaves out is still named.
--   fair_value       the position's published fair value, for the finding's size
-- No reason needs a per-fund parameter today, so no parameter seed is read (spec 2.3 item 6 would add one).
-- Reads the observation table, the facts and the seed: no production file, value or id.
with value as (
    select accession, context_id, cik, report_date, field, status, reason
    from {{ ref('int_observation_field') }}
    where status_class = 'unresolved'
)

, seed as (
    select reason_id, string_split(fields, ';') as field_list, rank, kind, version, in_ledger
    from {{ ref('unresolved_reason') }}
)

, held as (
    select
        v.*
        , f.fair_value
        , list_filter([
            case when v.reason = 'values_differ' then 'values_differ' end
            , case when v.reason = 'pik_printed_not_tagged' then 'pik_printed_not_tagged' end
            , case when v.reason = 'no_fx_rate' then 'currency_tag_unconvertible' end
            , case when v.reason = 'printed_date_out_of_range' then 'printed_date_out_of_range' end
            , case when v.reason = 'unresolved_marker' then 'unresolved_marker' end
            , case when v.status = 'no_heading_at_level' then 'no_heading_at_level' end
            , case when v.reason = 'text_not_read'
                    and ((v.field in ('interest_rate', 'interest_rate_kind') and f.pending_rule_interest_rate is not null)
                         or (v.field = 'interest_rate_cash' and f.pending_rule_interest_rate_cash is not null))
                then 'owner_rule_pending' end
            , case when v.reason = 'text_not_read' and f.population = 'pik_tag_only' and f.coupon_reading
                    and f.reference_rate_status = 'not_printed'
                then 'pik_only_no_margin' end
            , case when v.reason = 'pik_above_printed_total' then 'pik_above_printed_total' end
            , case when v.reason = 'printed_total_differs' then 'printed_total_differs' end
            , case when v.reason = 'printed_total_not_read' then 'printed_total_not_read' end
            , case when v.reason = 'text_not_read' and f.number_without_rule then 'printed_number_no_rule' end
            , case when v.reason = 'text_not_read' and f.r2b_applied and f.all_in_rate_read is null
                then 'margin_reading_no_all_in' end
            , case when v.reason = 'text_not_read'
                    and ((v.field <> 'spread' and f.all_in_rate_read is not null)
                         or (v.field = 'spread' and f.printed_spread is not null)
                         or (f.reference_rate is not null and f.pik_spread_read is not null)
                         -- version 2 (owner 2026-12-14, built 2026-12-15): a reference rate read alone, no margin
                         or (f.reference_rate is not null and f.printed_spread is null and f.pik_spread_read is null))
                then 'read_input_unused' end
            , case when v.reason = 'text_not_read' and f.placed and f.rate_column_present and f.rate_cell_blank
                then 'nothing_printed_in_rate_column' end
            , case when v.reason = 'text_not_read' and f.placed and not f.rate_column_present and not f.rate_header_present
                    and f.header_status in ('one_line', 'two_lines')
                then 'no_rate_column' end
            , case when v.reason = 'text_not_read' and f.placed and not f.rate_column_present and f.rate_header_present
                then 'rate_header_no_rule' end
            , case when v.reason = 'text_not_read' and not coalesce(f.placed, false) then 'not_placed' end
          ], x -> x is not null) as holds
    from value v
    left join {{ ref('int_reason_fact') }} f on f.accession = v.accession and f.context_id = v.context_id
)

, fit as (
    select h.accession, h.context_id, h.field, s.reason_id, s.rank
    from held h
    cross join unnest(h.holds) as u(reason_id)
    join seed s on s.reason_id = u.reason_id and list_contains(s.field_list, h.field)
)

, chosen as (
    select
        accession
        , context_id
        , field
        , arg_min(reason_id, rank) as reason_id
        , list(reason_id order by rank) as reasons_holding
    from fit
    group by all
)

select
    h.accession
    , h.context_id
    , h.cik
    , h.report_date
    , h.field
    , h.status
    , h.reason as reader_reason
    , coalesce(c.reason_id, 'unexplained') as reason_id
    , s.rank
    , s.kind
    , s.version
    , s.in_ledger
    , coalesce(c.reasons_holding, []::varchar[]) as reasons_holding
    , h.fair_value
from held h
left join chosen c on c.accession = h.accession and c.context_id = h.context_id and c.field = h.field
left join seed s on s.reason_id = coalesce(c.reason_id, 'unexplained')
