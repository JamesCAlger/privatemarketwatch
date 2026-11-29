-- Text slice C task C8 (2026-11-29): the constraints K1 to K10 (macro class_constraint_eval, seed class_constraint) on invented positions.
-- Returns every (case, constraint) whose verdict is not the expected one, every expected pair the macro did not return, and every case
-- whose family is not the family of its category in the real seed. Ceiling 0 (error). The invented positions need a class value to be
-- positions at all, so this test names categories; the model and the macro name none.
-- Each case lists only the constraints it is about; the others are not checked here.
--   c01 loan with principal and a rate                         K1 pass (a debt position with terms)
--   c02 loan with no facts, fair value above zero              K1 fail no_terms
--   c03 FALSE POSITIVE: loan, a ZERO principal, fair value above zero -> K1 pass (slice L ruling 29a: a zero counts as present there)
--   c04 loan, only zero facts, fair value not above zero       K1 fail no_terms_fair_value_not_positive (the N6 zero rule)
--   c05 FALSE POSITIVE: loan, a non-zero fact, fair value not above zero -> K1 pass
--   c06 FALSE POSITIVE: preferred equity with a rate and a spread -> K2 not_applicable (a preferred is not a K2 case; owner question 4), K3 not_applicable preferred_with_rate
--   c07 common equity with a spread                            K2 fail spread
--   c08 common equity with a reference rate only               K2 fail reference_rate
--   c09 FALSE POSITIVE: common equity with a share count and no principal -> K4 pass, K2 pass
--   c10 equity with a principal                                K4 fail principal
--   c11 FALSE POSITIVE: loan with principal and shares         K5 pass
--   c12 loan with shares and no principal                      K5 fail shares_no_principal
--   c13 warrant with a rate                                    K6 fail rate; FALSE POSITIVE: K2 and K4 pass (a warrant with no spread, no principal)
--   c14 fund interest with a spread                            K7 fail spread
--   c15 structured equity with principal and rate              K8 not_applicable principal+rate (never fails)
--   c16 loan with no lien                                      K9 not_applicable no_lien_stated; c17 FALSE POSITIVE: loan with a lien -> K9 no reason
--   c18 cash with shares and a rate                            K10 fail rate+shares
--   c19 no category: every constraint not_applicable no_category
--   c20 loan whose only category source is the label, no facts K1 fail no_terms; label_only
--   c21 FALSE POSITIVE: preferred equity with a principal      K4 fail (a preferred is equity too) while K2 does not apply
--   c22 FALSE POSITIVE: a debt constraint does not apply to equity (no facts on a common equity) K1 not_applicable, no reason
with cases as (
    select * from (values
        ('c01', 'loan', 'debt', 'cell', 'first_lien', true, true, false, false, false, true, false),
        ('c02', 'loan', 'debt', 'cell', 'first_lien', false, false, false, false, false, false, false),
        ('c03', 'loan', 'debt', 'cell', 'first_lien', true, false, false, false, false, false, false),
        ('c04', 'loan', 'debt', 'cell', 'first_lien', true, false, false, false, false, false, true),
        ('c05', 'loan', 'debt', 'cell', 'first_lien', true, false, false, false, false, true, true),
        ('c06', 'preferred_equity', 'equity', 'cell', null, false, true, true, true, false, true, false),
        ('c07', 'common_equity', 'equity', 'cell', null, false, false, true, false, false, true, false),
        ('c08', 'common_equity', 'equity', 'cell', null, false, false, false, true, false, true, false),
        ('c09', 'common_equity', 'equity', 'cell', null, false, false, false, false, true, false, false),
        ('c10', 'equity_unspecified', 'equity', 'heading', null, true, false, false, false, false, true, false),
        ('c11', 'loan', 'debt', 'cell', 'first_lien', true, false, false, false, true, true, false),
        ('c12', 'loan', 'debt', 'cell', 'first_lien', false, true, false, false, true, true, false),
        ('c13', 'warrant', 'equity', 'cell', null, false, true, false, false, true, true, false),
        ('c14', 'fund_interest', 'fund', 'heading', null, false, false, true, false, false, true, false),
        ('c15', 'structured_equity', 'structured', 'heading', null, true, true, false, false, false, true, false),
        ('c16', 'loan', 'debt', 'cell', null, true, true, false, false, false, true, false),
        ('c17', 'loan', 'debt', 'cell', 'first_lien', true, true, false, false, false, true, false),
        ('c18', 'cash', 'cash', 'role', null, false, true, false, false, true, true, false),
        ('c19', null, null, null, null, true, true, true, false, false, true, false),
        ('c20', 'loan', 'debt', 'label', 'first_lien', false, false, false, false, false, false, false),
        ('c21', 'preferred_equity', 'equity', 'cell', null, true, false, false, false, false, true, false),
        ('c22', 'common_equity', 'equity', 'cell', null, false, false, false, false, false, false, false)
    ) t(accession, category, family, category_source, lien, has_principal, has_rate, has_spread, has_reference_rate, has_shares
        , has_nonzero_fact, fair_value_not_positive)
)

, base as (
    select accession, 'x' as context_id, '1' as cik, date '2026-03-31' as report_date, category, category_source, family, lien
        , has_principal, has_rate, has_spread, has_reference_rate, has_shares, has_nonzero_fact, fair_value_not_positive
    from cases
)

, got as ({{ class_constraint_eval('base') }})

, expected as (
    select * from (values
        ('c01', 'K1', 'pass', null), ('c02', 'K1', 'fail', 'no_terms'), ('c03', 'K1', 'pass', null)
        , ('c04', 'K1', 'fail', 'no_terms_fair_value_not_positive'), ('c05', 'K1', 'pass', null)
        , ('c06', 'K2', 'not_applicable', null), ('c06', 'K3', 'not_applicable', 'preferred_with_rate'), ('c06', 'K4', 'pass', null)
        , ('c07', 'K2', 'fail', 'spread'), ('c08', 'K2', 'fail', 'reference_rate')
        , ('c09', 'K4', 'pass', null), ('c09', 'K2', 'pass', null), ('c09', 'K5', 'not_applicable', null)
        , ('c10', 'K4', 'fail', 'principal')
        , ('c11', 'K5', 'pass', null), ('c12', 'K5', 'fail', 'shares_no_principal'), ('c12', 'K1', 'pass', null)
        , ('c13', 'K6', 'fail', 'rate'), ('c13', 'K2', 'pass', null), ('c13', 'K4', 'pass', null)
        , ('c14', 'K7', 'fail', 'spread')
        , ('c15', 'K8', 'not_applicable', 'principal+rate')
        , ('c16', 'K9', 'not_applicable', 'no_lien_stated'), ('c17', 'K9', 'not_applicable', null)
        , ('c18', 'K10', 'fail', 'rate+shares')
        , ('c19', 'K1', 'not_applicable', 'no_category'), ('c19', 'K4', 'not_applicable', 'no_category'), ('c19', 'K10', 'not_applicable', 'no_category')
        , ('c20', 'K1', 'fail', 'no_terms; label_only')
        , ('c21', 'K4', 'fail', 'principal'), ('c21', 'K2', 'not_applicable', null), ('c21', 'K3', 'not_applicable', null)
        , ('c22', 'K1', 'not_applicable', null), ('c22', 'K9', 'not_applicable', null)
    ) t(accession, constraint_name, result, reason)
)

select e.accession, e.constraint_name, 'expected ' || e.result || ' / ' || coalesce(e.reason, '-') || ', got '
    || coalesce(g.result, '(no row)') || ' / ' || coalesce(g.reason, '-') as problem
from expected e
left join got g on g.accession = e.accession and g.constraint_name = e.constraint_name
where g.accession is null or g.result <> e.result or g.reason is distinct from e.reason
union all
select accession, 'family', 'the case family is not the seed family of its category'
from cases c
left join {{ ref('class_category') }} s on s.value = c.category
where c.category is not null and s.family is distinct from c.family
union all
select accession, constraint_name, 'more than one row for a case and constraint'
from got group by accession, constraint_name having count(*) > 1
