-- Footnote statuses slice (2026-12-17; spec section 3): the published positions whose commitment marks and the fund's own commitments
-- table disagree, by company name. One row per position and group.
--   marked_not_in_table          the position has a commitment status and the table does not list its company
--   undrawn_note_positive_value  the note says nothing was drawn and the fair value is above zero
-- The third group, a company in the table with none of its positions marked, is a listing outside the ledger (owner ruling 2026-12-17):
-- scripts/footnote_statuses/q_listing_in_table_not_marked.sql.
-- A position counts as listed when its strict company key or its loose key (macro commitment_company_loose_key) equals that of a company
-- in the same filing's table. The loose key is for this comparison only, never for identity; it can join two legal forms of one name
-- (measured: 13 pairs, one of them L.P. against LLC), which can hide a disagreement and cannot create one.
-- A name spelled two ways reads as a disagreement. Agreement shows the company has a commitment, not that this row is the one.
-- commitment_status, cik and report_date come from int_observation (the published values); int_position_commitment_status is read only
-- by int_observation_field.
with code as (
    select accession, context_id
        , bool_or(status_code = 'undrawn') as says_undrawn
    from {{ ref('int_position_status') }}
    group by 1, 2
)

, position as (
    select o.accession, o.context_id, o.cik, o.report_date, o.commitment_status, o.fair_value, o.issuer, o.instrument_text
        , {{ commitment_company_key('o.issuer') }} as company_key
        , coalesce(c.says_undrawn, false) as says_undrawn
    from {{ ref('int_observation') }} o
    left join code c on c.accession = o.accession and c.context_id = o.context_id
)

, judged as (
    select p.*
        , exists (
            select 1 from {{ ref('int_commitment_company') }} l
            where l.accession = p.accession
                and (l.company_key = p.company_key
                    or {{ commitment_company_loose_key('l.company_key') }} = {{ commitment_company_loose_key('p.company_key') }})
        ) as in_table
    from position p
)

, grouped as (
    select *, 'marked_not_in_table' as group_id from judged where commitment_status is not null and not in_table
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
