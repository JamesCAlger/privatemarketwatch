-- Slice 6 (2026-12-15; owner ruling of 2026-12-14 "After the S4 and S5 build", docs/2026-12-11-slice-6-plan.md): the all-in rate and
-- the cash leg of a position whose spread the signed class rule R2b set, where the page prints no all-in rate, are ABSENT, not
-- unresolved. The filing gives a reference rate and a margin and no all-in number; such a row waits for slice 8 (a derived all-in rate)
-- and is not a finding. A status change, not a value (both fields stay empty; int_observation_field then gives the rate kind no value
-- and the same status). A reading rule beside the spread rules and the page-over-tag rule: no owner signature key of its own, never a
-- row of class_value_rule_signed; it rests on R2b being signed and applied. int_field_classed applies it (rule_kind reading_rule).
-- One row per published position (int_row_corrected is_published) where all of these hold:
--   - the signed class rule R2b sets the spread (int_class_value_candidate rule R2b, field spread, a value; R2b in
--     class_value_rule_signed): the margin reading of a PIK-only row with a printed reference rate;
--   - the corrected interest_rate and interest_rate_cash rows are both unresolved with reason text_not_read (a reader reason other than
--     text_not_read, a value or a correction keeps the row out);
--   - neither field has a class candidate (signed or not): a class rule would take precedence, and the two kinds must not meet
--     (test int_field_classed_reading_rule_applied);
--   - the accepted printed-rate read holds no all-in rate (int_text_rate_read.all_in_rate null, or no read row): the page prints none
--     that a rule reads. A row where the read holds an all-in rate is NOT here (its rate stays as it is);
--   - the fund declares the margin reading pik_only_is_margin on the report date (stg_reading_rule).
--   reading_rule_id  the fund's pik_only_is_margin rule (the lowest id where two are in force)
--   spread           the spread R2b set, kept for the reader of this listing
-- Corrected side (reads int_field_corrected, the class candidates and the warehouse's own read); nothing here reads production's
-- values, ids or files. The facts are what our readers saw: an all-in rate the page layer misses would make the absent status wrong.
with published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, r2b as (
    select c.accession, c.context_id, c.value_after as spread
    from {{ ref('int_class_value_candidate') }} c
    semi join {{ ref('class_value_rule_signed') }} s on s.rule_key = c.rule
    where c.rule = 'R2b' and c.field = 'spread' and c.value_after is not null
)

, rate_candidate as (
    select distinct accession, context_id
    from {{ ref('int_class_value_candidate') }}
    where field in ('interest_rate', 'interest_rate_cash')
)

, val as (
    select
        f.accession
        , f.context_id
        , any_value(f.cik) as cik
        , any_value(f.report_date) as report_date
        , any_value(f.status) filter (where f.field = 'interest_rate') as rate_row_status
        , any_value(f.reason) filter (where f.field = 'interest_rate') as rate_row_reason
        , any_value(f.status) filter (where f.field = 'interest_rate_cash') as cash_row_status
        , any_value(f.reason) filter (where f.field = 'interest_rate_cash') as cash_row_reason
    from {{ ref('int_field_corrected') }} f
    semi join published p on p.accession = f.accession and p.context_id = f.context_id
    semi join r2b r on r.accession = f.accession and r.context_id = f.context_id
    where f.field in ('interest_rate', 'interest_rate_cash')
    group by 1, 2
)

, all_in_read as (
    select accession, context_id from {{ ref('int_text_rate_read') }} where all_in_rate is not null
)

, reading as (
    select cik, rule_id, valid_from, valid_to
    from {{ ref('stg_reading_rule') }}
    where action = 'pik_only_is_margin'
)

, scope as (
    select v.accession, v.context_id, v.cik, v.report_date, min(g.rule_id) as reading_rule_id
    from val v
    join reading g
        on g.cik = v.cik
        and (g.valid_from is null or g.valid_from <= v.report_date) and (g.valid_to is null or g.valid_to >= v.report_date)
    where v.rate_row_status = 'unresolved' and v.rate_row_reason = 'text_not_read'
      and v.cash_row_status = 'unresolved' and v.cash_row_reason = 'text_not_read'
    group by all
)

select
    s.accession
    , s.context_id
    , s.cik
    , s.report_date
    , r.spread
    , 'margin_reading_no_all_in' as reason
    , s.reading_rule_id
from scope s
join r2b r on r.accession = s.accession and r.context_id = s.context_id
anti join rate_candidate k on k.accession = s.accession and k.context_id = s.context_id
anti join all_in_read a on a.accession = s.accession and a.context_id = s.context_id
