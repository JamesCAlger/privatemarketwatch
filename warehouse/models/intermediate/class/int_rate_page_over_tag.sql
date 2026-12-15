-- Slice 6 S6a (2026-12-14; owner ruling "page against tag", docs/2026-12-11-slice-6-plan.md, measured in docs/s4a_spread_rule_built.md
-- section 4): the page takes precedence over the tag where the page number is read from a column of the schedule AND by an ACCEPTED
-- reading rule; never from the instrument name, never by a rule that is only proposed. A READING rule beside the two spread rules: no
-- owner signature key, not a row of seed class_value_rule, never gated by class_value_rule_signed. int_field_classed applies the rows
-- decided here (rule_kind reading_rule).
-- The page number is int_text_rate_read.all_in_rate: the accepted printed-rate read, which takes numbers only from cells of columns a
-- rate_column rule names (int_text_rate_read_cell). A proposed read (int_text_rate_proposed, int_text_check_number_tag) is not read
-- here: a pair only a proposed rule reads is left as it is (check int_page_tag_differs_detail lists it).
-- One row per published position (int_row_corrected is_published) of one of two cases, on the all-in rate only:
--   printed_wins   the accepted read's all-in status is printed_wins_over_tag (a rate_printed_wins rule covers the filing, table and
--                  printed row: one filing's shifted rate tags), and the corrected interest_rate row holds the tag as an all-in rate
--                  (status normalised, rate_kind all_in, no correction: a correction's value stands).
--   tags_differ    the corrected interest_rate row is unresolved, reason values_differ (two interest-rate tags of the position
--                  disagree), and the accepted read holds an all-in rate the page prints with no single tag to compare
--                  (read_no_tag). The page then chooses between the tags: it must equal one of them.
-- Both cases need the fund's interest-rate reading rate_is_all_in on the row (int_field_corrected.action) and no cash-pay tag
-- (int_field_corrected interest_rate_cash value_filed null), so the cash leg is derived as macro rate_reading derives it.
--   page_value     int_text_rate_read.all_in_rate (percent)
--   tag_value      printed_wins: the corrected all-in value (the tag). tags_differ: the tag the page equals (null where none)
--   tag_values     the position's interest-rate tags in percent (value_numeric x 100 of every concept_map interest_rate_tag fact),
--                  sorted; the facts, from the filing
--   pik_rate       the corrected PIK rate (a correction may supply it)
--   decision, reason: the first that holds (tolerances var text_number_tolerance, the read's own tag tolerance, and var
--   pik_above_rate_margin, as macro rate_reading):
--     1. a read all-in cell of the position sits in the column the fund's page name rule takes the issuer or the instrument from
--        (int_page_name_rule, same table_signature): not_applied, page_in_name_column (the page number is read from the name)
--     2. the read's all-in source is a whole-coupon PIK number (all_in_source pik_coupon): not_applied, page_is_pik_coupon
--     3. the read's PIK status is conflict or differs_from_tag (a second PIK figure on the row, or one the tag does not hold):
--        not_applied, second_pik_figure
--     4. the read prints a PIK and the corrected PIK rate is not a value: not_applied, pik_printed_not_tagged
--     5. page x 100 or page / 100 equals a tag of the position (a scale misprint: a printed 0.0725 against a tagged 7.25):
--        not_applied, scale_misprint
--     6. tags_differ and the page equals no tag: not_applied, page_matches_no_tag
--     7. the corrected PIK rate is above page + margin: not_applied, pik_above_page
--     8. otherwise: page; reason printed_wins_over_tag or page_chooses_tag
--   interest_rate        the page number where decided
--   interest_rate_cash   the page less the PIK rate where a PIK rate is a value, else the page (macro rate_reading, rate_is_all_in)
--   reading_rule_id      int_text_rate_read.all_in_rate_rule_id: the rate_printed_wins rule (printed_wins) or the accepted rate rule
--                        that read the all-in number (tags_differ)
-- int_field_classed sets interest_rate and interest_rate_cash from the decided rows; int_observation_field then writes kind all_in.
-- Corrected side; reads the filing's facts (stg_filed_fact) and the warehouse's own reads only; nothing here reads production's
-- values, ids or files.
{% set tol = var('text_number_tolerance') %}
with published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, corrected as (
    select
        f.accession
        , f.context_id
        , any_value(f.cik) as cik
        , any_value(f.report_date) as report_date
        , any_value(f.status) filter (where f.field = 'interest_rate') as ir_status
        , any_value(f.reason) filter (where f.field = 'interest_rate') as ir_reason
        , any_value(f.rate_kind) filter (where f.field = 'interest_rate') as ir_kind
        , any_value(f.action) filter (where f.field = 'interest_rate') as ir_action
        , any_value(f.correction_id) filter (where f.field = 'interest_rate') as ir_correction_id
        , any_value(f.value) filter (where f.field = 'interest_rate') as ir_value
        , any_value(f.value_filed) filter (where f.field = 'interest_rate_cash') as cash_filed
        , any_value(f.correction_id) filter (where f.field = 'interest_rate_cash') as cash_correction_id
        , any_value(f.value) filter (where f.field = 'pik_rate') as pik_rate
    from {{ ref('int_field_corrected') }} f
    semi join published p on p.accession = f.accession and p.context_id = f.context_id
    where f.field in ('interest_rate', 'interest_rate_cash', 'pik_rate')
    group by 1, 2
)

, read as (
    select accession, context_id, all_in_rate, all_in_rate_status, all_in_rate_rule_id, all_in_source, pik_rate_status
    from {{ ref('int_text_rate_read') }}
    where all_in_rate is not null and all_in_rate_status in ('printed_wins_over_tag', 'read_no_tag')
)

, scope as (
    select
        c.*
        , r.all_in_rate as page_value
        , r.all_in_rate_status
        , r.all_in_rate_rule_id
        , r.all_in_source
        , r.pik_rate_status as read_pik_status
        , case when r.all_in_rate_status = 'printed_wins_over_tag' then 'printed_wins' else 'tags_differ' end as case_kind
    from corrected c
    join read r on r.accession = c.accession and r.context_id = c.context_id
    where c.ir_action = 'rate_is_all_in' and c.cash_filed is null and c.cash_correction_id is null
      and (
        (r.all_in_rate_status = 'printed_wins_over_tag' and c.ir_status = 'normalised' and c.ir_kind = 'all_in'
         and c.ir_correction_id is null)
        or (r.all_in_rate_status = 'read_no_tag' and c.ir_status = 'unresolved' and c.ir_reason = 'values_differ'
            and c.ir_correction_id is null)
      )
)

, tag as (
    -- the position's interest-rate tags in percent, from the filing (concept_map read_field interest_rate_tag)
    select f.accession, f.context_id, list_sort(list(distinct cast(f.value_numeric as double) * 100)) as tag_values
    from {{ ref('stg_filed_fact') }} f
    semi join scope s on s.accession = f.accession and s.context_id = f.context_id
    join {{ ref('concept_map') }} m on m.concept_local = f.concept_local and f.concept_namespace glob m.namespace_pattern
    where m.read_field = 'interest_rate_tag' and f.value_numeric is not null and not coalesce(f.is_nil, false)
    group by 1, 2
)

, name_column as (
    -- the columns a page name rule takes the issuer or the instrument from, per fund and table
    select cik, table_signature, issuer_column as header_signature from {{ ref('int_page_name_rule') }} where issuer_column is not null
    union
    select cik, table_signature, instrument_column from {{ ref('int_page_name_rule') }} where instrument_column is not null
)

, in_name_column as (
    select distinct c.accession, c.context_id
    from {{ ref('int_text_rate_read_cell') }} c
    semi join scope s on s.accession = c.accession and s.context_id = c.context_id
    join {{ ref('int_text_column_unit') }} u on u.unit_key = c.unit_key
    join name_column n on n.cik = u.cik and n.table_signature = u.table_signature and n.header_signature = u.header_signature
    where c.status = 'read' and (c.field in ('all_in_rate', 'fixed_rate') or (c.field = 'pik_rate' and c.whole_coupon))
)

, fact as (
    select
        s.*
        , t.tag_values
        , case
            when s.case_kind = 'printed_wins' then s.ir_value
            else list_filter(t.tag_values, x -> abs(x - s.page_value) <= {{ tol }})[1]
          end as tag_value
        , n.accession is not null as page_in_name_column
        , list_bool_or(list_transform(
              list_concat(coalesce(t.tag_values, []::double[]), case when s.ir_value is not null then [s.ir_value] else []::double[] end)
              , x -> abs(s.page_value * 100 - x) <= {{ tol }} or abs(s.page_value - x * 100) <= {{ tol }})) as scale_misprint
    from scope s
    left join tag t on t.accession = s.accession and t.context_id = s.context_id
    left join in_name_column n on n.accession = s.accession and n.context_id = s.context_id
)

, decided as (
    select
        *
        , case
            when page_in_name_column then 'page_in_name_column'
            when all_in_source = 'pik_coupon' then 'page_is_pik_coupon'
            when read_pik_status in ('conflict', 'differs_from_tag') then 'second_pik_figure'
            when read_pik_status is distinct from 'not_printed' and pik_rate is null then 'pik_printed_not_tagged'
            when coalesce(scale_misprint, false) then 'scale_misprint'
            when case_kind = 'tags_differ' and tag_value is null then 'page_matches_no_tag'
            when pik_rate > page_value + {{ var('pik_above_rate_margin') }} then 'pik_above_page'
            when case_kind = 'printed_wins' then 'printed_wins_over_tag'
            else 'page_chooses_tag'
          end as reason
    from fact
)

select
    accession
    , context_id
    , cik
    , report_date
    , case_kind
    , page_value
    , tag_value
    , tag_values
    , pik_rate
    , case when reason in ('printed_wins_over_tag', 'page_chooses_tag') then 'page' else 'not_applied' end as decision
    , reason
    , case when reason in ('printed_wins_over_tag', 'page_chooses_tag') then page_value end as interest_rate
    , case when reason in ('printed_wins_over_tag', 'page_chooses_tag') then page_value - coalesce(pik_rate, 0) end
        as interest_rate_cash
    , all_in_rate_rule_id as reading_rule_id
from decided
