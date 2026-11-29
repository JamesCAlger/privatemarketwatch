-- Text slice C task C2: the real roll-up rules (seed class_rollup through int_class_rollup and macro class_rollup_match)
-- on invented combinations, against the expected result of each target field. Returns every case whose best rule gives a
-- different value or status, or is missing, or is tied. Ceiling 0: each case is a rule's own fixture.
-- Cases: u1 a unitranche term loan to a company rolls up to First Lien, Term Loan, DIRECT_LENDING; l1 a last-out loan to
-- First Lien; s1 a structured_equity row rolls up to STRUCTURED_CREDIT for both asset_class and index_classification and
-- NOT to PRIVATE_EQUITY or COMMON_EQUITY (the false positive a word rule would make); e1 an equity_unspecified row in a
-- company gives EQUITY_COMMON, PRIVATE_EQUITY, COMMON_EQUITY, no lien; e2 the same in a fund vehicle leaves asset_class
-- and index_classification undecided and gives exposure FUND; w1 a revolver: the specific rule it_revolver beats the '*'
-- rule it_other (Revolver, not empty); w2 units: only the '*' rule matches (empty type); f1 a fund interest: FUND, FUND,
-- undecided; d1 a subordinated loan to a fund vehicle: no lien (not DIRECT_LENDING), PRIVATE_CREDIT_FUND; o1 other
-- secured debt to a company: no lien value in production's set, so empty; c1 cash: LIQUID whatever the issuer kind.
with combo as (
    select * from (values
        ('u1', 'loan', 'unitranche', 'term_loan', 'company')
        , ('l1', 'loan', 'first_lien_last_out', null, 'company')
        , ('s1', 'structured_equity', null, 'bond_or_note', 'company')
        , ('e1', 'equity_unspecified', null, 'units', 'company')
        , ('e2', 'equity_unspecified', null, 'units', 'fund_vehicle')
        , ('w1', 'loan', 'first_lien', 'revolver', 'company')
        , ('w2', 'common_equity', null, 'units', 'company')
        , ('f1', 'fund_interest', null, 'lp_or_llc_interest', 'fund_vehicle')
        , ('d1', 'loan', 'subordinated', 'certificate', 'fund_vehicle')
        , ('o1', 'debt_unspecified', 'other_secured', null, 'company')
        , ('c1', 'cash', null, null, 'fund_vehicle')
    ) as c(combo_id, category, lien, instrument_type, issuer_kind)
)
, expected as (
    select * from (values
        ('u1', 'asset_category', 'LOAN', 'value'), ('u1', 'lien_position', 'First Lien', 'value')
        , ('u1', 'instrument_type', 'Term Loan', 'value'), ('u1', 'asset_class', 'PRIVATE_CREDIT', 'value')
        , ('u1', 'exposure_type', 'DIRECT', 'value'), ('u1', 'index_classification', 'DIRECT_LENDING', 'value')
        , ('l1', 'lien_position', 'First Lien', 'value'), ('l1', 'instrument_type', '(empty)', 'value')
        , ('s1', 'asset_category', 'EQUITY_COMMON', 'value'), ('s1', 'asset_class', 'STRUCTURED_CREDIT', 'value')
        , ('s1', 'index_classification', 'STRUCTURED_CREDIT', 'value'), ('s1', 'lien_position', '(empty)', 'value')
        , ('s1', 'exposure_type', 'DIRECT', 'value')
        , ('e1', 'asset_category', 'EQUITY_COMMON', 'value'), ('e1', 'asset_class', 'PRIVATE_EQUITY', 'value')
        , ('e1', 'index_classification', 'COMMON_EQUITY', 'value'), ('e1', 'lien_position', '(empty)', 'value')
        , ('e1', 'instrument_type', '(empty)', 'value'), ('e1', 'exposure_type', 'DIRECT', 'value')
        , ('e2', 'asset_class', null, 'undecided'), ('e2', 'index_classification', null, 'undecided')
        , ('e2', 'exposure_type', 'FUND', 'value')
        , ('w1', 'instrument_type', 'Revolver', 'value'), ('w1', 'lien_position', 'First Lien', 'value')
        , ('w2', 'instrument_type', '(empty)', 'value')
        , ('f1', 'asset_category', 'FUND', 'value'), ('f1', 'exposure_type', 'FUND', 'value')
        , ('f1', 'asset_class', null, 'undecided'), ('f1', 'index_classification', null, 'undecided')
        , ('d1', 'lien_position', '(empty)', 'value'), ('d1', 'index_classification', 'PRIVATE_CREDIT_FUND', 'value')
        , ('d1', 'asset_class', 'PRIVATE_CREDIT', 'value'), ('d1', 'exposure_type', 'FUND', 'value')
        , ('o1', 'lien_position', '(empty)', 'value'), ('o1', 'asset_category', 'LOAN', 'value')
        , ('c1', 'exposure_type', 'LIQUID', 'value'), ('c1', 'asset_class', 'CASH', 'value')
        , ('c1', 'index_classification', 'CASH', 'value')
    ) as e(combo_id, target_field, target_value, target_status)
)
, got as (
    select * from {{ class_rollup_match('combo') }} m where m.is_best
)
, rules_that_must_win as (
    select * from (values ('w1', 'instrument_type', 'it_revolver')) as w(combo_id, target_field, rule_id)
)
select e.combo_id, e.target_field, e.target_value as expected_value, e.target_status as expected_status,
       g.target_value as got_value, g.target_status as got_status, g.rule_id, g.n_best
from expected e
left join got g on g.combo_id = e.combo_id and g.target_field = e.target_field
where g.combo_id is null
   or g.n_best > 1
   or g.target_status is distinct from e.target_status
   or g.target_value is distinct from e.target_value
union all
select w.combo_id, w.target_field, w.rule_id, 'must win', g.target_value, g.target_status, g.rule_id, g.n_best
from rules_that_must_win w
left join got g on g.combo_id = w.combo_id and g.target_field = w.target_field
where g.rule_id is distinct from w.rule_id
