-- CI fixture only (enabled by --vars ci_fixture: true, which only warehouse/ci/run_fixture_build.py passes). Text slice C task C4: the
-- class read on the fixture. Returns every expectation that does not hold. The cases (fund 1 is 0000000001, fund 3 0000000003):
--   refined   fund 3 c-2: heading Zephyr (fixture rule: debt_unspecified, first_lien, revolver), cell First Lien Secured Debt - Term Loan
--             (loan, first_lien, term_loan): category loan refined from the cell; lien first_lien agree, checked
--   differ    fund 3 c-2: type, the cell's term_loan published, the heading's revolver held (cell_differs_from_heading); one finding
--             with the two positions c-2 and c-3
--   heading   fund 3 c-4: its cell has no rule, so category debt_unspecified and type revolver come from the heading alone
--   cash      fund 1 c-10: a cash row with no class text: category cash, source role
--   label_only (fix round 1) fund 1 c-3: no page instrument; the label's loan and first_lien are published, graded untested
--   corrected text (fix round 1) fund 1 c-36: a name correction supplies its instrument text; read from it by int_class_corrected_page
--   after corrections  fund 1 c-27: published only after corrections, read by int_class_corrected_page (no category: its printed row has
--             no instrument text and the label is a check only)
{{ config(enabled=var('ci_fixture', false)) }}
with r as (
    select cik, context_id, field, value, status, source, grade, held_summary from {{ ref('int_text_class_read') }}
)

, expect as (
    select * from (values
        ('0000000003', 'c-2', 'category', 'loan', 'refined', 'cell', 'untested', null),
        ('0000000003', 'c-2', 'lien', 'first_lien', 'agree', 'heading', 'checked', null),
        ('0000000003', 'c-2', 'instrument_type', 'term_loan', 'differ', 'cell', 'untested', 'cell_differs_from_heading:revolver'),
        ('0000000003', 'c-4', 'category', 'debt_unspecified', 'one_source', 'heading', 'untested', null),
        ('0000000003', 'c-4', 'instrument_type', 'revolver', 'one_source', 'heading', 'untested', null),
        ('0000000001', 'c-10', 'category', 'cash', 'one_source', 'role', 'untested', null),
        -- fix round 1 (ruling 16): c-3's page prints no instrument; its label's category and lien are published, label_only
        ('0000000001', 'c-3', 'category', 'loan', 'label_only', 'label', 'untested', null),
        ('0000000001', 'c-3', 'lien', 'first_lien', 'label_only', 'label', 'untested', null)
    ) t(cik, context_id, field, value, status, source, grade, held_summary)
)

select e.cik, e.context_id, e.field, 'read row differs from the expectation' as problem
from expect e
left join r on r.cik = e.cik and r.context_id = e.context_id and r.field = e.field
where r.cik is null or r.value is distinct from e.value or r.status is distinct from e.status or r.source is distinct from e.source
   or r.grade is distinct from e.grade or r.held_summary is distinct from e.held_summary
union all
select '0000000001', 'c-27', 'read_by', 'not read after corrections'
where not exists (select 1 from {{ ref('int_class_position') }}
                  where cik = '0000000001' and context_id = 'c-27' and read_by = 'corrected_page')
union all
-- fix round 1 (review M3, M6): c-36's instrument text comes from a name correction; the after-corrections entry point reads it from the
-- corrected cell (read_by corrected_text) and publishes its class
select '0000000001', 'c-36', 'read_by', 'not read from the corrected instrument text'
where not exists (select 1 from {{ ref('int_class_position') }}
                  where cik = '0000000001' and context_id = 'c-36' and read_by = 'corrected_text' and category = 'loan'
                    and category_source = 'cell')
union all
select '0000000003', '-', 'finding', 'no cell_differs_from_heading finding with two positions'
where not exists (select 1 from {{ ref('int_text_class_finding') }}
                  where cik = '0000000003' and constraint_name = 'cell_differs_from_heading' and positions = 2)
union all
-- text slice C task C8: the class constraints on the fixture. c-21 is a loan whose category came from the label and whose row has no terms
-- (K1 fail, reason no_terms; label_only); c-31 is an equity position with a tagged principal (K4 fail); each is one finding.
select '0000000001', 'c-21', 'K1', 'class constraint K1 not failed with reason no_terms; label_only'
where not exists (select 1 from {{ ref('int_text_class_constraint') }}
                  where cik = '0000000001' and context_id = 'c-21' and constraint_name = 'K1' and result = 'fail'
                    and reason = 'no_terms; label_only')
union all
select '0000000001', 'c-31', 'K4', 'class constraint K4 not failed with reason principal'
where not exists (select 1 from {{ ref('int_text_class_constraint') }}
                  where cik = '0000000001' and context_id = 'c-31' and constraint_name = 'K4' and result = 'fail' and reason = 'principal')
union all
select '0000000001', '-', 'finding', 'class constraint findings are not two'
where (select count(*) from {{ ref('int_text_class_constraint_finding') }} where cik = '0000000001') <> 2
union all
-- text slice C task C9: c-31's principal is a candidate of rule no_principal_on_equity (to be emptied), and with the sign-off seed empty
-- int_field_classed does not apply it: the published principal stays the corrected one
select '0000000001', 'c-31', 'principal_amount', 'no candidate of no_principal_on_equity on the principal'
where not exists (select 1 from {{ ref('int_class_value_candidate') }}
                  where cik = '0000000001' and context_id = 'c-31' and field = 'principal_amount' and rule_name = 'no_principal_on_equity'
                    and value_before is not null and value_after is null)
union all
select '0000000001', 'c-31', 'principal_amount', 'candidate applied or value changed without a signature'
where not exists (select 1 from {{ ref('int_field_classed') }}
                  where cik = '0000000001' and context_id = 'c-31' and field = 'principal_amount' and not applied
                    and reason = 'candidate_not_signed' and value is not distinct from value_before and value is not null)
