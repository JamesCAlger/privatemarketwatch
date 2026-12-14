-- Decides, for every position row both this layer and production have, whether each rate field agrees with
-- production and, where it does not, why (spec intermediate_spine.md section 8, D1; slice 4 Task 4). One row per
-- (accession, context_id, field).
--
-- Rows: cmp_row_set side = 'both', both bases, quarters in cmp_excluded_quarter left out. Joined on accession and
-- context id, as cmp_amount is. Production is the comparison side only: nothing here changes a value of this layer.
-- Since slice 5 Task 5 this layer's side is the corrected value (int_field_corrected; value_normalised beside it, the
-- value before corrections, and correction_id, the correction that set it), and production's row is joined on
-- cmp_row_set's production_context_id (an adopted rate-only pair whose merged production row keeps the giver's id).
-- Field pairs (this layer, int_field_corrected -> production, stg_holdings):
--   interest_rate      -> interest_rate        (the all-in rate, percent)
--   interest_rate_cash -> interest_rate_cash   (the cash leg, percent)
--   pik_rate           -> pik_rate             (percent)
--   spread             -> basis_spread         (percent)
--   maturity_date      -> maturity_date        (date; this layer's value_date)
--   rate_kind          -> interest_rate_kind   (text; this layer's rate_kind on the interest_rate row)
-- Second measure: production's interest_rate_reported (its filed rate after its size scaling, before the reading) is
-- kept beside the interest_rate pair as value_production_reported; it is not compared. basis_spread_kind ('unresolved'
-- on every row of the five funds) and maturity_precision are not compared (docs/baseline_rates_2026-11-23.md).
-- Equal: |difference| <= var('cmp_rate_tolerance') percentage points for the four rates (both sides multiply one
-- tagged fraction by 100: the largest difference on agreeing rows is float rounding, below 4e-15); same date; same text.
-- Outcome: equal, differs, new_empty (production has a value, this layer none), production_empty, both_empty.
--
-- cause is set by rules on row features, first match wins, never by a list of ids. Closed list as cmp_amount. Null on
-- equal and both_empty rows. The evidence behind each rule is in docs/baseline_rates_2026-11-23.md.
--   Corrections (slice 5 Task 5; the corrected value is compared, so a correction both sides apply is equal). A
--   covering correction is a loaded value correction of a field that sets this one (correction_cover) with a target
--   row on this position in int_correction_application; it is used when its outcome is applied or no_op.
--   needs_correction|correction_<outcome>_<reason>  covering corrections are loaded on the row and none is used here
--        (rejected, failed or deferred, the outcome and reason of the first): production may apply what this layer
--        does not. Ceiling 0 on every field: such a row fails the build until it is looked at.
--   owner_review|pik_correction_leaves_spread_unread  the spread: a PIK-rate correction applied on the row makes it a
--        row whose spread rule needs the printed total margin (text_not_read), while the value before correction
--        equals production's (Task 4 review, minor 3; owner item: keep the spread as before when only the PIK rate is
--        corrected, or leave it unread like its filed peers). The reading is not changed here.
--   not_yet_explained|correction_applied_value_differs  a correction applied on this field and production holds
--        another value, with no rule below to say why. Checked last, before none; its own ceiling.
--   needs_store_not_loaded|production_corrected_no_loaded_store  production names a covering field, none is loaded.
--   needs_store_not_loaded|same_identifier_context_fill_not_built  production's src_filled_fields names a covering
--        field, the row is not a taker of an adopted pair here, and another context of the filing with the same
--        identifier label carries a rate fact and no fair value: production's dedupe filled the missing rate from
--        that sibling context (pipeline/bdc_filings.py _deduplicate_bdc_holdings, the fill of lines 1338-1392). Not
--        built here.
--   needs_store_not_loaded|rate_only_context_not_adopted  production's src_filled_fields names a covering field and
--        neither rule above applies: production moved the rate facts of a neighbouring rate-only context onto this
--        row (pipeline/source_encodings.py adopt_rate_only_contexts) and this layer's structural rule
--        (int_rate_adjacent, slice 5 Task 4) did not pair it. A taker this layer did pair falls through to the rules
--        below (its difference is not the adoption).
--   needs_store_not_loaded|whole_coupon_pik_not_read  production's src_transforms has pik_rate:whole_coupon_printed:
--        it stored the printed coupon as the PIK rate (wrapper procedure pik_margin_reading whole_coupon,
--        pipeline/whole_coupon_pik.py; printed text, not built here). Rate, cash leg, PIK rate and kind only.
--   needs_store_not_loaded|identifier_text_not_read  production's source for the field is identifier_text: it read
--        the value from the investment identifier's text (pipeline/staging_bdc.py, the _text_* fallbacks). For the
--        rate, cash leg and kind also when production's PIK rate came from that text (the legs follow from it).
--   needs_store_not_loaded|printed_maturity_not_read  maturity, this side empty (new_empty): production's source is
--        ixbrl_field_status or printed_page, a date read from the printed schedule row (pipeline/bdc_xbrl_html_bridge.py
--        apply_ixbrl_field_status_overlay). Since slice 6 S1 this layer reads the printed maturity too
--        (int_text_maturity_read), so the rows left are the ones it does not place or read.
--   convention|past_dated_printed_maturity_withheld  maturity, production empty, this layer's action read_printed_date
--        and the date before the report date (slice 6 S1): production downgrades a header-confirmed printed maturity
--        before the report date to validation_needed and stores none (bdc_xbrl_html_bridge.py apply_maturity_signature);
--        this layer stores the date as printed (matured loans still held).
--   not_yet_explained|printed_maturity_production_empty  maturity, production empty, this layer's action
--        read_printed_date, the date not before the report date (slice 6 S1): no cause found yet (design note
--        docs/s1_maturity_design.md section 7). Its own ceiling per basis.
--   needs_store_not_loaded|printed_reference_rate_column_not_read  src_transforms has interest_rate:from_spread_tag or
--        basis_spread:fixed_coupon: production read 'no reference rate' in the printed reference-rate column and
--        moved the spread tag to the rate or withdrew it (apply_ixbrl_field_status_overlay).
--   convention|cash_equals_all_in_owner_ruling  the cash leg, production empty, this layer's reason cash_equals_all_in:
--        under rate_is_all_in with no PIK rate read this layer stores cash = all-in (owner ruling A, 2026-11-23);
--        production's code sets the cash leg only where a PIK rate is read. A deliberate difference of convention.
--   needs_store_not_loaded|printed_pik_not_read  the cash leg, this layer's reason pik_printed_not_tagged (controller
--        ruling R1, 2026-11-23): the rate's printed cell names a PIK no tag carries, so this layer stores no cash leg;
--        production's cash leg comes from that printed PIK (a loaded correction of the PIK rate, or identifier text).
--        Checked second, before the correction and identifier-text rules.
--   not_yet_explained|rule_conflict  this layer's reason is rule_conflict on a rate field. No cause is known for a
--        conflict: it was labelled a PIK-only text gap while the two PIK-only readings tied, but since the ruling of
--        2026-11-23 those rows are text_not_read and rate-field conflicts are 0 (guard at ceiling 0), so any such row
--        is unexplained and fails the not_yet_explained ceiling.
--   needs_store_not_loaded|printed_rate_type_and_loan_class_not_read  this layer's reason is text_not_read on a
--        PIK-only row (no spread read here): pik_only_is_coupon and pik_only_is_margin need the printed rate type and
--        the loan class (action_field.unread_input printed_rate_type_and_loan_class; controller ruling 2026-11-23).
--   needs_store_not_loaded|printed_total_margin_not_read  this layer's reason is text_not_read on a row with a spread
--        read here: the printed total margin decides printed_margin_cash_plus_pik (unread_input printed_total_margin).
--   owner_review|scale_decided_by_size_in_production  this layer's reason is scale_not_decided (a ratio-unit value
--        above 1): production keeps or rescales it by its size (pipeline/staging_bdc.py _prepare_bdc). Not a
--        convention: no filer rule says which scale the tag is in (controller ruling, slice 4 Task 3). Since owner
--        ruling B (2026-11-23) a fund scale rule per filing decides most such values (int_rate_scale); 0 rows here in
--        the build of that day (the 6 left unscaled are both_empty).
--   owner_review|two_values_filed_production_keeps_first  this layer's reason is values_differ (one concept filed
--        twice with different numbers, slice 4 Task 2): production keeps the first fact in the instance
--        (pipeline/bdc_filings.py, "keep first non-None"), this layer withholds the value (D5).
--   not_yet_explained|none  anything else.
-- Agreement between the two sides shows they agree. It does not show either is right: a rate both pipelines read
-- wrongly in the same way is equal here, and a rate missing on both sides is both_empty.
with both_rows as (
    select c.basis, c.accession, c.context_id, coalesce(c.production_context_id, c.context_id) as production_context_id,
        c.cik, c.report_date
    from {{ ref('cmp_row_set') }} c
    where c.side = 'both'
      and not exists (
          select 1 from {{ ref('cmp_excluded_quarter') }} x where x.cik = c.cik and x.report_date = c.report_date
      )
)

, prod as (
    select
        accession_number as accession
        , src_context_id as context_id
        , interest_rate
        , interest_rate_cash
        , interest_rate_reported
        , interest_rate_kind
        , pik_rate
        , basis_spread
        , maturity_date
        , interest_rate_source
        , basis_spread_source
        , pik_rate_source
        , maturity_date_source
        , coalesce(src_transforms, '') as src_transforms
        , coalesce(src_filled_fields, '') as src_filled_fields
        , corrected_fields
        , bdc_investment_identifier
    from {{ ref('stg_holdings') }}
    where src_context_id is not null
)

, field_list as (
    -- the field, this layer's row in int_field_normalised, production's column, its value class and production's
    -- source column for it
    select * from (values
        ('interest_rate', 'interest_rate', 'interest_rate', 'number', 'interest_rate_source'),
        ('interest_rate_cash', 'interest_rate_cash', 'interest_rate_cash', 'number', 'interest_rate_source'),
        ('pik_rate', 'pik_rate', 'pik_rate', 'number', 'pik_rate_source'),
        ('spread', 'spread', 'basis_spread', 'number', 'basis_spread_source'),
        ('maturity_date', 'maturity_date', 'maturity_date', 'date', 'maturity_date_source'),
        ('rate_kind', 'interest_rate', 'interest_rate_kind', 'text', 'interest_rate_source')
    ) v(field, normalised_field, production_field, value_class, source_column)
)

, correction_cover as (
    -- which production fields, when a correction sets them, set the compared field (the all-in rate, its cash leg
    -- and its kind follow from the rate, the PIK rate and the kind; production's names)
    select * from (values
        ('interest_rate', 'interest_rate'), ('interest_rate', 'interest_rate_kind'), ('interest_rate', 'pik_rate'),
        ('interest_rate_cash', 'interest_rate'), ('interest_rate_cash', 'interest_rate_kind'),
        ('interest_rate_cash', 'pik_rate'), ('interest_rate_cash', 'interest_rate_cash'),
        ('rate_kind', 'interest_rate'), ('rate_kind', 'interest_rate_kind'), ('rate_kind', 'pik_rate'),
        ('pik_rate', 'pik_rate'),
        ('spread', 'basis_spread'),
        ('maturity_date', 'maturity_date')
    ) v(field, correction_field)
)

, norm as (
    select accession, context_id, field, value, value_normalised, value_date, value_date_normalised, rate_kind,
        rate_kind_normalised, action, rule_id, status, reason, correction_id
    from {{ ref('int_field_corrected') }}
    where field in ('interest_rate', 'interest_rate_cash', 'pik_rate', 'spread', 'maturity_date')
)

, application as (
    -- correction targets on positions, with whether the correction was used here (applied or no_op)
    select accession, context_id, field as correction_field, outcome, reason,
        outcome in ('applied', 'no_op') as is_used
    from {{ ref('int_correction_application') }}
    where kind = 'value' and context_id is not null
)

, pairs as (
    select
        b.basis
        , b.accession
        , b.context_id
        , fl.field
        , fl.production_field
        , fl.value_class
        , b.cik
        , b.report_date
        , case when fl.value_class = 'number' then n.value end as value_new
        , case when fl.value_class = 'number' then n.value_normalised end as value_normalised
        , case when fl.value_class = 'date' then n.value_date_normalised end as date_normalised
        , case when fl.value_class = 'text' then n.rate_kind_normalised end as text_normalised
        , n.correction_id
        , case fl.field
            when 'interest_rate' then p.interest_rate
            when 'interest_rate_cash' then p.interest_rate_cash
            when 'pik_rate' then p.pik_rate
            when 'spread' then p.basis_spread
          end as value_production
        , case when fl.field = 'interest_rate' then p.interest_rate_reported end as value_production_reported
        , case when fl.value_class = 'date' then n.value_date end as date_new
        , case when fl.value_class = 'date' then p.maturity_date end as date_production
        , case when fl.value_class = 'text' then n.rate_kind end as text_new
        , case when fl.value_class = 'text' then p.interest_rate_kind end as text_production
        , n.action as new_action
        , n.rule_id as new_rule_id
        , n.status as new_status
        , n.reason as new_reason
        , case fl.source_column
            when 'interest_rate_source' then p.interest_rate_source
            when 'pik_rate_source' then p.pik_rate_source
            when 'basis_spread_source' then p.basis_spread_source
            when 'maturity_date_source' then p.maturity_date_source
          end as production_source
        , p.pik_rate_source as production_pik_source
        , p.src_transforms
        , p.src_filled_fields
        , p.corrected_fields
        , p.bdc_investment_identifier
    from both_rows b
    cross join field_list fl
    join prod p on p.accession = b.accession and p.context_id = b.production_context_id
    left join norm n
        on n.accession = b.accession and n.context_id = b.context_id and n.field = fl.normalised_field
)

, outcomes as (
    select
        *
        , case
            when value_class = 'text' then
                case
                    when text_new is null and text_production is null then 'both_empty'
                    when text_new is null then 'new_empty'
                    when text_production is null then 'production_empty'
                    when text_new = text_production then 'equal'
                    else 'differs'
                end
            when value_class = 'date' then
                case
                    when date_new is null and date_production is null then 'both_empty'
                    when date_new is null then 'new_empty'
                    when date_production is null then 'production_empty'
                    when date_new = date_production then 'equal'
                    else 'differs'
                end
            when value_new is null and value_production is null then 'both_empty'
            when value_new is null then 'new_empty'
            when value_production is null then 'production_empty'
            when abs(value_new - value_production) <= {{ var('cmp_rate_tolerance') }} then 'equal'
            else 'differs'
          end as outcome
    from pairs
)

, open_pairs as (
    select * from outcomes where outcome in ('differs', 'new_empty', 'production_empty')
)

, loaded_correction as (
    -- covering corrections with a target on the row: whether any is used here, and the outcome and reason of the first
    -- unused one (by outcome, then reason)
    select
        o.accession
        , o.context_id
        , o.field
        , bool_or(a.is_used) as any_used
        , min(case when not a.is_used then a.outcome || '_' || coalesce(a.reason, '') end) as unused_outcome
    from open_pairs o
    join correction_cover cc on cc.field = o.field
    join application a
        on a.accession = o.accession and a.context_id = o.context_id and a.correction_field = cc.correction_field
    group by 1, 2, 3
)

, pik_applied as (
    -- a PIK-rate correction applied on the row
    select distinct accession, context_id
    from application
    where correction_field = 'pik_rate' and outcome = 'applied'
)

, adopted_taker as (
    select distinct accession, taker_context_id as context_id
    from {{ ref('int_rate_adjacent') }}
)

, same_label_rate_sibling as (
    -- open rows with another context of the filing under the same identifier label that carries a rate fact (rate,
    -- cash-pay rate, spread or PIK rate concept) and no fair value fact
    select distinct o.accession, o.context_id
    from open_pairs o
    join {{ ref('int_context_feature') }} me on me.accession = o.accession and me.context_id = o.context_id
    join {{ ref('int_context_feature') }} sib
        on sib.accession = o.accession and sib.identifier_label = me.identifier_label and sib.context_id <> o.context_id
    where sib.fair_value_fact_count = 0
      and exists (
          select 1
          from {{ ref('stg_filed_fact') }} f
          join {{ ref('concept_map') }} m
              on m.field in ('rate', 'spread', 'pik_rate') and m.concept_local = f.concept_local
              and f.concept_namespace glob m.namespace_pattern
          where f.accession = sib.accession and f.context_id = sib.context_id
      )
)

, production_named as (
    -- production's corrected_fields, or its src_filled_fields, names a covering field
    select
        o.accession
        , o.context_id
        , o.field
        , bool_or(regexp_matches(coalesce(o.corrected_fields, ''), '(^|;)' || cc.correction_field || '([;:=]|$)'))
            as production_corrected
        , bool_or(regexp_matches(o.src_filled_fields, '(^|[,;])' || cc.correction_field || '([,;]|$)'))
            as production_filled
    from open_pairs o
    join correction_cover cc on cc.field = o.field
    group by 1, 2, 3
)

, spread_read as (
    -- open rows on which this layer read a spread fact (a row with a spread and a PIK rate, not a PIK-only row)
    select distinct o.accession, o.context_id
    from open_pairs o
    join {{ ref('int_field_read') }} r
        on r.accession = o.accession and r.context_id = o.context_id and r.field = 'spread'
    where r.status <> 'absent' and not coalesce(r.is_nil, false)
)

, featured as (
    select
        o.*
        , lc.accession is not null as has_loaded_correction
        , coalesce(lc.any_used, false) as loaded_correction_used
        , lc.unused_outcome
        , pa.accession is not null as has_pik_applied
        , tk.accession is not null as is_adopted_taker
        , sl.accession is not null as has_same_label_rate_sibling
        , coalesce(pn.production_corrected, false) as production_corrected
        , coalesce(pn.production_filled, false) as production_filled
        , regexp_matches(o.src_transforms, '(^|;)pik_rate:whole_coupon_printed(;|$)') as whole_coupon
        , regexp_matches(o.src_transforms, '(^|;)(interest_rate:from_spread_tag|basis_spread:fixed_coupon)(;|$)')
            as reference_column_move
        , sr.accession is not null as spread_read
    from open_pairs o
    left join loaded_correction lc on lc.accession = o.accession and lc.context_id = o.context_id and lc.field = o.field
    left join production_named pn on pn.accession = o.accession and pn.context_id = o.context_id and pn.field = o.field
    left join spread_read sr on sr.accession = o.accession and sr.context_id = o.context_id
    left join pik_applied pa on pa.accession = o.accession and pa.context_id = o.context_id
    left join adopted_taker tk on tk.accession = o.accession and tk.context_id = o.context_id
    left join same_label_rate_sibling sl on sl.accession = o.accession and sl.context_id = o.context_id
)

, caused as (
    select
        accession
        , context_id
        , field
        , case
            -- first: production's cash leg is empty because its code sets a cash leg only from a read PIK rate; this
            -- layer's is the all-in rate by owner ruling A. Whatever else differs on the row (a correction of the rate,
            -- a moved spread), production would still leave this cash leg empty
            when field = 'interest_rate_cash' and new_reason = 'cash_equals_all_in' and outcome = 'production_empty'
                then 'convention|cash_equals_all_in_owner_ruling'
            -- controller ruling R1: this layer leaves the cash leg empty because the rate's printed cell names a PIK that
            -- no tag carries; production holds a cash leg that comes from the printed PIK (through a loaded correction
            -- of the PIK rate, or its identifier-text reading). Checked before those causes: the reason this side is
            -- empty is the unread printed PIK, whatever route production took
            when field = 'interest_rate_cash' and new_reason = 'pik_printed_not_tagged'
                then 'needs_store_not_loaded|printed_pik_not_read'
            -- slice 5 Task 5: covering corrections loaded on the row, none used here
            when has_loaded_correction and not loaded_correction_used
                then 'needs_correction|correction_' || unused_outcome
            -- slice 5 Task 5 (Task 4 review, minor 3): a PIK correction leaves the spread unread; before it the spread
            -- equalled production's
            when field = 'spread' and new_reason = 'text_not_read' and has_pik_applied and value_production is not null
                 and abs(value_normalised - value_production) <= {{ var('cmp_rate_tolerance') }}
                then 'owner_review|pik_correction_leaves_spread_unread'
            when production_corrected and not has_loaded_correction
                then 'needs_store_not_loaded|production_corrected_no_loaded_store'
            when production_filled and not is_adopted_taker and has_same_label_rate_sibling
                then 'needs_store_not_loaded|same_identifier_context_fill_not_built'
            when production_filled and not is_adopted_taker then 'needs_store_not_loaded|rate_only_context_not_adopted'
            when whole_coupon and field in ('interest_rate', 'interest_rate_cash', 'pik_rate', 'rate_kind')
                then 'needs_store_not_loaded|whole_coupon_pik_not_read'
            when production_source = 'identifier_text' then 'needs_store_not_loaded|identifier_text_not_read'
            when field in ('interest_rate', 'interest_rate_cash', 'rate_kind') and production_pik_source = 'identifier_text'
                then 'needs_store_not_loaded|identifier_text_not_read'
            -- slice 6 S1: this layer reads the printed maturity, so the rule holds only where this side is still empty
            when field = 'maturity_date' and outcome = 'new_empty'
                 and production_source in ('ixbrl_field_status', 'printed_page')
                then 'needs_store_not_loaded|printed_maturity_not_read'
            -- slice 6 S1: production withholds a header-confirmed printed maturity before the report date
            -- (pipeline/bdc_xbrl_html_bridge.py apply_maturity_signature); this layer stores it as printed
            when field = 'maturity_date' and outcome = 'production_empty' and new_action = 'read_printed_date'
                 and date_new < report_date
                then 'convention|past_dated_printed_maturity_withheld'
            -- slice 6 S1: a printed maturity this layer reads where production holds none, for no cause found yet
            -- (design note section 7: whole tables production does not overlay, and rows its row match missed; not
            -- examined)
            when field = 'maturity_date' and outcome = 'production_empty' and new_action = 'read_printed_date'
                then 'not_yet_explained|printed_maturity_production_empty'
            when reference_column_move and field in ('interest_rate', 'interest_rate_cash', 'spread', 'rate_kind')
                then 'needs_store_not_loaded|printed_reference_rate_column_not_read'
            when new_reason = 'rule_conflict' then 'not_yet_explained|rule_conflict'
            when new_reason = 'text_not_read' and spread_read
                then 'needs_store_not_loaded|printed_total_margin_not_read'
            when new_reason = 'text_not_read'
                then 'needs_store_not_loaded|printed_rate_type_and_loan_class_not_read'
            when new_reason = 'scale_not_decided' then 'owner_review|scale_decided_by_size_in_production'
            when new_reason = 'values_differ' then 'owner_review|two_values_filed_production_keeps_first'
            when correction_id is not null then 'not_yet_explained|correction_applied_value_differs'
            else 'not_yet_explained|none'
          end as cause_key
    from featured
)

select
    o.basis
    , o.accession
    , o.context_id
    , o.field
    , o.cik
    , o.report_date
    , o.basis = 'published' as is_published
    , o.value_new
    , o.value_normalised
    , o.value_production
    , o.value_new - o.value_production as difference
    , o.value_production_reported
    , o.date_new
    , o.date_normalised
    , o.date_production
    , o.text_new
    , o.text_normalised
    , o.text_production
    , o.correction_id
    , o.outcome
    , split_part(c.cause_key, '|', 1) as cause
    , nullif(split_part(c.cause_key, '|', 2), '') as cause_detail
    , o.new_action
    , o.new_rule_id
    , o.new_status
    , o.new_reason
    , o.production_source
from outcomes o
left join caused c on c.accession = o.accession and c.context_id = o.context_id and c.field = o.field
