-- Footnote statuses slice (2026-12-17; spec section 3): the published positions whose commitment marks and the fund's own commitments
-- table disagree, by company name. One row per position and group.
--   marked_not_in_table          the position has a commitment status and the table does not list its company
--   in_table_not_marked          the table lists the company and none of its published positions is marked (a commitment status, or the
--                                issuer commitment note, which is used here only and never published)
--   undrawn_note_positive_value  the note says nothing was drawn and the fair value is above zero
-- A name spelled two ways reads as a disagreement. Agreement shows the company has a commitment, not that this row is the one.
-- commitment_status, cik and report_date come from int_observation (the published values); int_position_commitment_status is read only
-- by int_observation_field.
with code as (
    select accession, context_id
        , bool_or(status_code = 'issuer_commitment') as has_issuer_note
        , bool_or(status_code = 'undrawn') as says_undrawn
    from {{ ref('int_position_status') }}
    group by 1, 2
)

, position as (
    select o.accession, o.context_id, o.cik, o.report_date, o.commitment_status, o.fair_value, o.issuer, o.instrument_text
        , {{ commitment_company_key('o.issuer') }} as company_key
        , coalesce(c.has_issuer_note, false) as has_issuer_note
        , coalesce(c.says_undrawn, false) as says_undrawn
    from {{ ref('int_observation') }} o
    left join code c on c.accession = o.accession and c.context_id = o.context_id
)

, judged as (
    select p.*
        , l.company_key is not null as in_table
        , bool_or(p.commitment_status is not null or p.has_issuer_note) over (partition by p.accession, p.company_key) as company_marked
    from position p
    left join {{ ref('int_commitment_company') }} l on l.accession = p.accession and l.company_key = p.company_key
)

, grouped as (
    select *, 'marked_not_in_table' as group_id from judged where commitment_status is not null and not in_table
    union all
    select *, 'in_table_not_marked' from judged where in_table and not company_marked
    union all
    select *, 'undrawn_note_positive_value' from judged where says_undrawn and fair_value > 0
)

select
    accession
    , context_id
    , cik
    , report_date
    , group_id
    , company_key
    , fair_value
    , group_id || ' | ' || coalesce(issuer, '') || ' | ' || coalesce(instrument_text, '') || ' | ' || accession || ' ' || context_id
        as example
from grouped
