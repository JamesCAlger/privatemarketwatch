-- Decides which open contexts a fund rule declares aggregates although they carry an investment identifier (read-layer
-- defects 1b, 2026-12-01; owner approval that day). The mirror of int_role_fund_position. int_source_row uses the match
-- only where a row would otherwise be unresolved for want of a term fact (rules 7 and 9) and no position rule releases
-- it; it never overrides rules 0 to 6, a cash row, or two scopes. Such a row gets role aggregate, role_rule 11.
--
-- Case: one fund, 2023-03-31 to 2025-03-31, tags its industry subtotals, issuer subtotals and fund total on an
-- investment identifier member whose text is the industry, the industry and issuer, or "Investments"; rule 6 misses 156
-- of them (no label children, or the label children do not sum).
--
-- Rules come from stg_reading_rule, action aggregate_without_term_fact, never copied here. A rule applies to its own
-- filer inside its dates (on the report date) and selects on the label only:
--   sel_label_pattern  a regular expression for the words of a POSITION's label, matched in full (case ignored) against
--                      the first '|'-segment of the identifier label (macro label_first_segment, as
--                      int_role_fund_position). The rule matches a context whose label the pattern does NOT match:
--                      a position's label that names its terms ("Interest Rate", "Maturity Date") stays out. A regular
--                      expression cannot say "does not contain" (RE2 has no look-ahead), hence the inversion.
--   parameter          a regular expression for the fund total's label, matched in full (case ignored) against the same
--                      segment: is_total true there (int_aggregate level total), else false (level subtotal).
-- A context matched by two rules carries match_count 2 and is left unresolved (tests/fund_rule_aggregate_one_match.sql).
with open_context as (
    select
        s.accession
        , s.context_id
        , s.cik
        , s.report_date
        , {{ label_first_segment('cf.identifier_label') }} as first_segment
    from {{ ref('int_role_structure') }} s
    join {{ ref('int_context_feature') }} cf on cf.accession = s.accession and cf.context_id = s.context_id
    where s.role is null
)

, rule as (
    select rule_id, cik, valid_from, valid_to, sel_label_pattern, parameter
    from {{ ref('stg_reading_rule') }}
    where action = 'aggregate_without_term_fact'
)

, matched as (
    select o.accession, o.context_id, r.rule_id, regexp_full_match(o.first_segment, r.parameter, 'i') as is_total
    from open_context o
    join rule r on r.cik = o.cik
        and (r.valid_from is null or r.valid_from <= o.report_date)
        and (r.valid_to is null or r.valid_to >= o.report_date)
        and o.first_segment <> ''
        and not regexp_full_match(o.first_segment, r.sel_label_pattern, 'i')
)

select
    accession
    , context_id
    , min(rule_id) as aggregate_rule_id
    , bool_or(is_total) as is_total
    , count(*) as match_count
from matched
group by 1, 2
