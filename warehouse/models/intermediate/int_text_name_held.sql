-- Text slice L task L5, extended in task L7: the values a name constraint failed on, held beside the field and not written into it.
-- One row per (accession, context_id, constraint_name): a position is in at most one held row of each constraint, and each held
-- row is in exactly one finding (int_text_name_finding).
--   N4_issuer_page_label, N5_instrument_page_label (task L5): one row per (accession, context_id, part) of int_text_name_read with
--     status differ. value: the label's value; page_value: the published page value; rule_id: the label's rule; page_rule_id: the
--     page's; difference_kind: case_only, punctuation_only, label_longer, page_longer, different.
--   N1, N2, N3 (hard), N6, N7, N9, N10 (task L7): one row per failure of int_text_name_constraint. value: the text tested (the label
--     for N1, the instrument text for N6 and N7, the label's core for N9, the issuer for N2, N3 and N10); the rule that gave it is in
--     page_rule_id where value_source is page and in rule_id where it is label (the other is null); reason: why it failed; detail:
--     words found, headings or the carry origin; fair_value_not_positive: N6 and N7 only.
--   N8 (carried issuer against the label) has no row of its own: a failure is already an N4 held row, and a held row is listed once.
-- Every failure is held (none dropped, none excused); a value is never changed. Agreement is consistency, not correctness.
select
    accession
    , context_id
    , cik
    , report_date
    , part
    , case part when 'issuer' then 'N4_issuer_page_label' else 'N5_instrument_page_label' end as constraint_name
    , other_value as value
    , other_rule_id as rule_id
    , value as page_value
    , rule_id as page_rule_id
    , difference_kind
    , null::varchar as reason
    , null::varchar as detail
    , null::boolean as fair_value_not_positive
from {{ ref('int_text_name_read') }}
where status = 'differ'
union all by name
select
    accession
    , context_id
    , cik
    , report_date
    , part
    , constraint_name
    , value
    , case when value_source = 'label' then value_rule_id end as rule_id
    , null::varchar as page_value
    , case when value_source = 'page' then value_rule_id end as page_rule_id
    , null::varchar as difference_kind
    , reason
    , detail
    , fair_value_not_positive
from {{ ref('int_text_name_constraint') }}
where result = 'fail'
  and constraint_name in ('N1_label_rebuild', 'N2_issuer_present', 'N3_page_part_source', 'N6_debt_instrument_facts'
                          , 'N7_equity_instrument_no_spread', 'N9_head_is_headings', 'N10_issuer_text_clean')
