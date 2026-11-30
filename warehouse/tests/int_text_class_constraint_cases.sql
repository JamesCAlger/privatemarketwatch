-- Text slice C task C8 (2026-11-29; fix round 1 rulings 27 to 29): the constraints K1 to K12 (macro class_constraint_eval, seed
-- class_constraint) on invented positions. Returns every (case, constraint) whose verdict is not the expected one, every expected pair the
-- macro did not return, and every case whose family is not the family of its category in the real seed. Ceiling 0 (error). The invented
-- positions need a class value to be positions at all, so this test names categories; the model and the macro name none.
-- Each case lists only the constraints it is about; the others are not checked here.
--   c01 loan with principal and a rate                         K1 pass; K12 no row of interest (a principal is tagged: not applicable, no reason)
--   c02 loan with no facts, fair value above zero              K1 fail no_terms; K12 not_applicable debt_without_principal/nothing
--   c03 FALSE POSITIVE: loan, a ZERO principal, fair value above zero -> K1 pass (slice L ruling 29a); K12 no reason (a zero is a tagged principal)
--   c04 loan, only zero facts, fair value not above zero       K1 fail no_terms_fair_value_not_positive (the N6 zero rule)
--   c05 FALSE POSITIVE: loan, a non-zero fact, fair value not above zero -> K1 pass
--   c06 FALSE POSITIVE: preferred equity with a rate and a spread -> K2 not_applicable, K3 not_applicable preferred_with_rate, K11 no reason
--   c07 common equity with a spread                            K2 fail spread; K11 not_applicable equity_with_rate
--   c08 common equity with a reference rate only               K2 fail reference_rate; K11 no reason (no rate, no spread)
--   c09 FALSE POSITIVE: common equity with a share count and no principal -> K4 pass (no reason), K2 pass, K11 no reason
--   c10 equity with a non-zero principal                       K4 fail principal
--   c11 FALSE POSITIVE: loan with principal and shares         K5 pass
--   c12 loan with shares and no principal                      K5 fail shares_no_principal; K12 listed (rate only)
--   c13 warrant with a rate                                    K6 fail rate; K2, K4 pass; K11 no reason (a warrant is not a K11 case)
--   c14 fund interest with a spread                            K7 fail spread
--   c15 structured equity with principal and rate              K8 not_applicable principal+rate
--   c16 loan with no lien                                      K9 not_applicable no_lien_stated; c17 FALSE POSITIVE: loan with a lien -> K9 no reason
--   c18 cash with shares and a rate                            K10 fail rate+shares
--   c19 no category: every constraint not_applicable no_category
--   c20 loan whose only category source is the label, no facts K1 fail no_terms; label_only
--   c21 FALSE POSITIVE: preferred equity with a principal      K4 fail (a preferred is equity too), K2 and K11 do not apply, K3 no reason (no rate)
--   c22 FALSE POSITIVE: common equity with no facts            K1 not_applicable, no reason; K11 no reason
--   c23 FALSE POSITIVE: warrant with only a share count        K6 pass
--   c24 FALSE POSITIVE: fund interest with no terms            K7 pass
--   c25 FALSE POSITIVE: cash with no terms                     K10 pass
--   c26 FALSE POSITIVE: equity with a tagged ZERO principal    K4 pass, reason zero_principal (ruling 27); a non-zero one is c10
--   c27 common equity with a fixed rate and no spread          K11 not_applicable equity_with_rate; K2 pass
--   c28 loan with a spread only                                K1 pass; K12 debt_without_principal/spread_only
--   c29 loan with a rate only                                  K12 debt_without_principal/rate_only
--   c30 loan with a rate and a spread                          K12 debt_without_principal/rate_and_spread
--   c31 FALSE POSITIVE: preferred equity with a rate and no K11 (ruling 28 excludes preferred), also a warrant: c13
with cases as (
    select * from (values
        ('c01', 'loan', 'debt', 'cell', 'first_lien', true, true, true, false, false, false, true, false),
        ('c02', 'loan', 'debt', 'cell', 'first_lien', false, false, false, false, false, false, false, false),
        ('c03', 'loan', 'debt', 'cell', 'first_lien', true, false, false, false, false, false, false, false),
        ('c04', 'loan', 'debt', 'cell', 'first_lien', true, false, false, false, false, false, false, true),
        ('c05', 'loan', 'debt', 'cell', 'first_lien', true, true, false, false, false, false, true, true),
        ('c06', 'preferred_equity', 'equity', 'cell', null, false, false, true, true, true, false, true, false),
        ('c07', 'common_equity', 'equity', 'cell', null, false, false, false, true, false, false, true, false),
        ('c08', 'common_equity', 'equity', 'cell', null, false, false, false, false, true, false, true, false),
        ('c09', 'common_equity', 'equity', 'cell', null, false, false, false, false, false, true, false, false),
        ('c10', 'equity_unspecified', 'equity', 'heading', null, true, true, false, false, false, false, true, false),
        ('c11', 'loan', 'debt', 'cell', 'first_lien', true, true, false, false, false, true, true, false),
        ('c12', 'loan', 'debt', 'cell', 'first_lien', false, false, true, false, false, true, true, false),
        ('c13', 'warrant', 'equity', 'cell', null, false, false, true, false, false, true, true, false),
        ('c14', 'fund_interest', 'fund', 'heading', null, false, false, false, true, false, false, true, false),
        ('c15', 'structured_equity', 'structured', 'heading', null, true, true, true, false, false, false, true, false),
        ('c16', 'loan', 'debt', 'cell', null, true, true, true, false, false, false, true, false),
        ('c17', 'loan', 'debt', 'cell', 'first_lien', true, true, true, false, false, false, true, false),
        ('c18', 'cash', 'cash', 'role', null, false, false, true, false, false, true, true, false),
        ('c19', null, null, null, null, true, true, true, true, false, false, true, false),
        ('c20', 'loan', 'debt', 'label', 'first_lien', false, false, false, false, false, false, false, false),
        ('c21', 'preferred_equity', 'equity', 'cell', null, true, true, false, false, false, false, true, false),
        ('c22', 'common_equity', 'equity', 'cell', null, false, false, false, false, false, false, false, false),
        ('c23', 'warrant', 'equity', 'cell', null, false, false, false, false, false, true, false, false),
        ('c24', 'fund_interest', 'fund', 'heading', null, false, false, false, false, false, false, false, false),
        ('c25', 'cash', 'cash', 'role', null, false, false, false, false, false, false, false, false),
        ('c26', 'common_equity', 'equity', 'cell', null, true, false, false, false, false, false, false, false),
        ('c27', 'common_equity', 'equity', 'cell', null, false, false, true, false, false, false, true, false),
        ('c28', 'loan', 'debt', 'cell', 'first_lien', false, false, false, true, false, false, true, false),
        ('c29', 'loan', 'debt', 'cell', 'first_lien', false, false, true, false, false, false, true, false),
        ('c30', 'loan', 'debt', 'cell', 'first_lien', false, false, true, true, false, false, true, false),
        ('c31', 'preferred_equity', 'equity', 'cell', null, false, false, true, false, false, false, true, false)
    ) t(accession, category, family, category_source, lien, has_principal, has_principal_nonzero, has_rate, has_spread
        , has_reference_rate, has_shares, has_nonzero_fact, fair_value_not_positive)
)

, base as (
    select accession, 'x' as context_id, '1' as cik, date '2026-03-31' as report_date, category, category_source, family, lien
        , has_principal, has_principal_nonzero, has_rate, has_spread, has_reference_rate, has_shares, has_nonzero_fact, fair_value_not_positive
    from cases
)

, got as ({{ class_constraint_eval('base') }})

, expected as (
    select * from (values
        ('c01', 'K1', 'pass', null), ('c01', 'K12', 'not_applicable', null)
        , ('c02', 'K1', 'fail', 'no_terms'), ('c02', 'K12', 'not_applicable', 'debt_without_principal/nothing')
        , ('c03', 'K1', 'pass', null), ('c03', 'K12', 'not_applicable', null)
        , ('c04', 'K1', 'fail', 'no_terms_fair_value_not_positive'), ('c05', 'K1', 'pass', null)
        , ('c06', 'K2', 'not_applicable', null), ('c06', 'K3', 'not_applicable', 'preferred_with_rate'), ('c06', 'K4', 'pass', null)
        , ('c06', 'K11', 'not_applicable', null)
        , ('c07', 'K2', 'fail', 'spread'), ('c07', 'K11', 'not_applicable', 'equity_with_rate')
        , ('c08', 'K2', 'fail', 'reference_rate'), ('c08', 'K11', 'not_applicable', null)
        , ('c09', 'K4', 'pass', null), ('c09', 'K2', 'pass', null), ('c09', 'K5', 'not_applicable', null), ('c09', 'K11', 'not_applicable', null)
        , ('c10', 'K4', 'fail', 'principal')
        , ('c11', 'K5', 'pass', null), ('c12', 'K5', 'fail', 'shares_no_principal'), ('c12', 'K1', 'pass', null)
        , ('c12', 'K12', 'not_applicable', 'debt_without_principal/rate_only')
        , ('c13', 'K6', 'fail', 'rate'), ('c13', 'K2', 'pass', null), ('c13', 'K4', 'pass', null), ('c13', 'K11', 'not_applicable', null)
        , ('c14', 'K7', 'fail', 'spread')
        , ('c15', 'K8', 'not_applicable', 'principal+rate')
        , ('c16', 'K9', 'not_applicable', 'no_lien_stated'), ('c17', 'K9', 'not_applicable', null)
        , ('c18', 'K10', 'fail', 'rate+shares')
        , ('c19', 'K1', 'not_applicable', 'no_category'), ('c19', 'K4', 'not_applicable', 'no_category'), ('c19', 'K10', 'not_applicable', 'no_category')
        , ('c19', 'K11', 'not_applicable', 'no_category'), ('c19', 'K12', 'not_applicable', 'no_category')
        , ('c20', 'K1', 'fail', 'no_terms; label_only')
        , ('c21', 'K4', 'fail', 'principal'), ('c21', 'K2', 'not_applicable', null), ('c21', 'K3', 'not_applicable', null)
        , ('c22', 'K1', 'not_applicable', null), ('c22', 'K9', 'not_applicable', null), ('c22', 'K11', 'not_applicable', null)
        , ('c23', 'K6', 'pass', null), ('c24', 'K7', 'pass', null), ('c25', 'K10', 'pass', null)
        , ('c26', 'K4', 'pass', 'zero_principal')
        , ('c27', 'K11', 'not_applicable', 'equity_with_rate'), ('c27', 'K2', 'pass', null)
        , ('c28', 'K1', 'pass', null), ('c28', 'K12', 'not_applicable', 'debt_without_principal/spread_only')
        , ('c29', 'K12', 'not_applicable', 'debt_without_principal/rate_only')
        , ('c30', 'K12', 'not_applicable', 'debt_without_principal/rate_and_spread')
        , ('c31', 'K11', 'not_applicable', null), ('c31', 'K3', 'not_applicable', 'preferred_with_rate')
    ) t(accession, constraint_name, result, reason)
)

select e.accession, e.constraint_name, 'expected ' || e.result || ' / ' || coalesce(e.reason, '-') || ', got '
    || coalesce(g.result, '(no row)') || ' / ' || coalesce(g.reason, '-') as problem
from expected e
left join got g on g.accession = e.accession and g.constraint_name = e.constraint_name
where g.accession is null or g.result <> e.result or g.reason is distinct from e.reason
union all
select accession, 'family', 'the case family is not the family of its category in the seed'
from cases c
left join {{ ref('class_category') }} s on s.value = c.category
where c.category is not null and s.family is distinct from c.family
union all
select accession, constraint_name, 'more than one row for a case and constraint'
from got group by accession, constraint_name having count(*) > 1
