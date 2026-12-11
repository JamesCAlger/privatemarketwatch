-- Totals slice T11 (2026-12-01): production's fair values on the printed blocks. Comparison side only, read-only: it
-- reads production's rows only through cmp_row_set (the bridge on accession and context id, never a position id), and
-- no model outside cmp_ reads it (pytests/test_text_models_no_production.py, test_cmp_block_is_read_by_no_other_model).
-- Nothing is written to production.
--
-- One row per DETERMINED block of int_block_check (membership_status determined). The members are int_block_member's,
-- the same as this layer's sum. For each block:
--   filed_value                the printed total, as filed
--   our_sum, our_difference    this layer's sum and difference (int_block_check; printed basis, after corrections)
--   production_sum             production's fair value of the same members: a position member counts the fair value of
--                              production's row at the member's (accession, context id) through cmp_row_set (rows of
--                              side both or production_only; cmp_row_set's context id already follows an adopted
--                              rate-only pair). A printed line member (a cash bucket printed inside the block) counts its
--                              printed value on both sides: it is a printed figure, not a position, and production has
--                              no row for it (line_sum). Summed as decimal(38, 10) per value, as int_block_check does.
--   production_difference      production_sum minus filed_value; production_difference_units in the block's printing unit
--   members_matched            position members with a production row
--   members_no_production_row  position members with none; no_production_row_value is this layer's value of them;
--                              no_production_row_causes the cmp_row_set causes of those rows (side new_only)
--   members_value_differs      matched members whose production fair value differs from this layer's counted value;
--                              member_value_difference is production's minus this layer's over them
--   prod_rows_in_span_not_member  production rows whose fair-value fact is printed in exactly one row, inside the block's
--                              span (the block's schedule, from its first member row to the row before the total), whose
--                              context is no member; prod_only_rows_in_span_not_member counts those this layer has no
--                              position for (cmp_row_set side production_only); prod_value_in_span_not_member sums their
--                              fair value. The bridge tells where a production row is printed only through its context's
--                              fair-value fact: prod_rows_unplaced_in_filing counts the filing's production rows with no
--                              such single placement, which no span can hold.
--   our_status, production_status  ties (difference exactly 0, the T6 tolerance of 0 printing units), not_tied, or
--                              not_comparable: this layer's block is partial or empty, or (production) the fund and date
--                              is left out of the comparison because production has no rows for it (cmp_excluded_quarter)
--   comparison                 both_tie, production_only_miss, our_only_miss, both_miss, not_comparable
--   production_miss_cause      where production does not tie, first match: same_as_ours (the two differences are
--                              equal: the miss is shared), no_production_row|<cause> (members production has no row for,
--                              all of one cmp_row_set cause; |mixed for several), value_differs (matched members whose
--                              values differ, none missing), not_yet_explained. Computed from the rows, never judged.
-- A tie of sums is consistency, not correctness. Where both sides miss, nothing here says which is right. Production's
-- data is the build cmp_row_set reads (the pipeline's published holdings).
with det as (
    select
        accession, cik, report_date, schedule_seq, row_index, context_id, block_id, block_key, level, printed_label
        , label_kind, filing_role, filed_value, our_sum, difference as our_difference, printing_unit, member_count
        , member_lines, line_sum, status as block_status
    from {{ ref('int_block_check') }}
    where membership_status = 'determined'
)

, excluded as (
    select cik, report_date from {{ ref('cmp_excluded_quarter') }}
)

, prod as (
    -- production's rows in the filings of the determined blocks, through the bridge
    select accession, context_id, production_context_id, side, cast(fair_value as decimal(38, 10)) as fv
    from {{ ref('cmp_row_set') }}
    where side <> 'new_only'
      and accession in (select accession from det)
)

, our_value as (
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from {{ ref('int_field_corrected') }}
    where field = 'fair_value' and status in ('normalised', 'corrected')
)

, member as (
    select
        m.accession
        , m.row_index
        , m.schedule_seq
        , m.member_kind
        , m.member_context_id
        , m.member_row_index
        , m.member_schedule_seq
        , p.accession is not null as has_production_row
        , p.fv as production_fv
        , o.fv as our_fv
        , n.cause as new_only_cause
    from {{ ref('int_block_member') }} m
    semi join det d on d.accession = m.accession and d.row_index = m.row_index
    left join prod p on m.member_kind = 'position' and p.accession = m.accession and p.context_id = m.member_context_id
    left join our_value o on m.member_kind = 'position' and o.accession = m.accession and o.context_id = m.member_context_id
    left join {{ ref('cmp_row_set') }} n
        on m.member_kind = 'position' and n.side = 'new_only' and n.accession = m.accession
        and n.context_id = m.member_context_id
)

, member_summed as (
    select
        accession
        , row_index
        , coalesce(sum(production_fv) filter (where member_kind = 'position'), 0) as production_position_sum
        , count(*) filter (where member_kind = 'position' and has_production_row) as members_matched
        , count(*) filter (where member_kind = 'position' and not has_production_row) as members_no_production_row
        , coalesce(sum(our_fv) filter (where member_kind = 'position' and not has_production_row), 0)
            as no_production_row_value
        , count(*) filter (where member_kind = 'position' and has_production_row
                           and production_fv is distinct from our_fv) as members_value_differs
        , coalesce(sum(production_fv - our_fv) filter (where member_kind = 'position' and has_production_row), 0)
            as member_value_difference
        , min(member_row_index) filter (where member_schedule_seq = schedule_seq) as first_member_row
        , list(member_context_id order by member_schedule_seq, member_row_index, member_context_id)
            filter (where member_kind = 'position' and not has_production_row) as no_production_row_contexts
        , list_sort(list(distinct coalesce(new_only_cause, 'none'))
            filter (where member_kind = 'position' and not has_production_row)) as no_production_row_causes
    from member
    group by 1, 2
)

-- where each production row is printed: its own context's visible fair-value fact, in exactly one row
, fair_value_fact as (
    select f.accession, f.context_id, f.fact_id
    from {{ ref('stg_filed_fact') }} f
    join {{ ref('concept_map') }} cm
        on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
    semi join prod p on p.accession = f.accession and p.production_context_id = f.context_id
)

, placed as (
    select fv.accession, fv.context_id, count(distinct pl.row_index) as printed_rows, min(pl.row_index) as row_index
    from fair_value_fact fv
    join {{ ref('stg_filed_fact_placement') }} pl on pl.accession = fv.accession and pl.fact_id = fv.fact_id
    where pl.row_index is not null and not pl.in_hidden
    group by 1, 2
)

, prod_placed as (
    select p.accession, p.context_id, p.side, p.fv, s.schedule_seq, pl.row_index
    from prod p
    left join placed pl on pl.accession = p.accession and pl.context_id = p.production_context_id and pl.printed_rows = 1
    left join {{ ref('stg_filed_document_row') }} dr on dr.accession = pl.accession and dr.row_index = pl.row_index
    left join {{ ref('int_page_schedule') }} s on s.accession = dr.accession and s.table_index = dr.table_index
)

, unplaced as (
    select accession, count(*) filter (where schedule_seq is null) as prod_rows_unplaced_in_filing
    from prod_placed
    group by 1
)

, span as (
    select d.accession, d.row_index, d.schedule_seq, coalesce(ms.first_member_row, d.row_index) as top_row
    from det d
    left join member_summed ms on ms.accession = d.accession and ms.row_index = d.row_index
)

, in_span as (
    select
        sp.accession
        , sp.row_index
        , count(*) as prod_rows_in_span_not_member
        , count(*) filter (where pp.side = 'production_only') as prod_only_rows_in_span_not_member
        , sum(pp.fv) as prod_value_in_span_not_member
    from span sp
    join prod_placed pp
        on pp.accession = sp.accession and pp.schedule_seq = sp.schedule_seq
        and pp.row_index >= sp.top_row and pp.row_index < sp.row_index
    anti join {{ ref('int_block_member') }} m
        on m.accession = sp.accession and m.row_index = sp.row_index and m.member_context_id = pp.context_id
    group by 1, 2
)

, compared as (
    select
        d.*
        , e.cik is not null as excluded_quarter
        , case when e.cik is null then ms.production_position_sum + coalesce(d.line_sum, 0) end as production_sum
        , coalesce(ms.members_matched, 0) as members_matched
        , coalesce(ms.members_no_production_row, 0) as members_no_production_row
        , coalesce(ms.no_production_row_value, 0) as no_production_row_value
        , coalesce(ms.members_value_differs, 0) as members_value_differs
        , coalesce(ms.member_value_difference, 0) as member_value_difference
        , ms.no_production_row_contexts
        , ms.no_production_row_causes
        , coalesce(i.prod_rows_in_span_not_member, 0) as prod_rows_in_span_not_member
        , coalesce(i.prod_only_rows_in_span_not_member, 0) as prod_only_rows_in_span_not_member
        , coalesce(i.prod_value_in_span_not_member, 0) as prod_value_in_span_not_member
        , coalesce(u.prod_rows_unplaced_in_filing, 0) as prod_rows_unplaced_in_filing
    from det d
    left join excluded e on e.cik = d.cik and e.report_date = d.report_date
    left join member_summed ms on ms.accession = d.accession and ms.row_index = d.row_index
    left join in_span i on i.accession = d.accession and i.row_index = d.row_index
    left join unplaced u on u.accession = d.accession
)

, statused as (
    select
        *
        , production_sum - filed_value as production_difference
        , cast((production_sum - filed_value) / printing_unit as double) as production_difference_units
        , case when block_status in ('ties', 'not_tied') then block_status else 'not_comparable' end as our_status
        , case when excluded_quarter then 'not_comparable'
               when production_sum = filed_value then 'ties' else 'not_tied' end as production_status
    from compared
)

select
    block_id
    , accession
    , cik
    , report_date
    , schedule_seq
    , row_index
    , context_id
    , block_key
    , level
    , printed_label
    , label_kind
    , filing_role
    , filed_value
    , our_sum
    , production_sum
    , our_difference
    , production_difference
    , printing_unit
    , production_difference_units
    , member_count
    , member_lines
    , line_sum
    , members_matched
    , members_no_production_row
    , no_production_row_value
    , no_production_row_contexts
    , no_production_row_causes
    , members_value_differs
    , member_value_difference
    , prod_rows_in_span_not_member
    , prod_only_rows_in_span_not_member
    , prod_value_in_span_not_member
    , prod_rows_unplaced_in_filing
    , excluded_quarter
    , our_status
    , production_status
    , case
        when our_status = 'not_comparable' or production_status = 'not_comparable' then 'not_comparable'
        when our_status = 'ties' and production_status = 'ties' then 'both_tie'
        when our_status = 'ties' then 'production_only_miss'
        when production_status = 'ties' then 'our_only_miss'
        else 'both_miss'
      end as comparison
    , case
        when production_status <> 'not_tied' then null
        when production_difference = our_difference then 'same_as_ours'
        when members_no_production_row > 0 and members_value_differs = 0 and len(no_production_row_causes) = 1
            then 'no_production_row|' || no_production_row_causes[1]
        when members_no_production_row > 0 and members_value_differs = 0 then 'no_production_row|mixed'
        when members_value_differs > 0 and members_no_production_row = 0 then 'value_differs'
        else 'not_yet_explained'
      end as production_miss_cause
from statused
