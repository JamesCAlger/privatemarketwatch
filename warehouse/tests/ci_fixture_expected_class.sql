-- CI fixture only (enabled by --vars ci_fixture: true, which only warehouse/ci/run_fixture_build.py passes). Text slice C task C4: the
-- class read on the fixture. Returns every expectation that does not hold. The cases (fund 1 is 0000000001, fund 3 0000000003):
--   refined   fund 3 c-2: heading Zephyr (fixture rule: debt_unspecified, first_lien, revolver), cell First Lien Secured Debt - Term Loan
--             (loan, first_lien, term_loan): category loan refined from the cell; lien first_lien agree, checked
--   differ    fund 3 c-2: type, the cell's term_loan published, the heading's revolver held (cell_differs_from_heading); one finding
--             with the two positions c-2 and c-3
--   heading   fund 3 c-4: its cell has no rule, so category debt_unspecified and type revolver come from the heading alone
--   cash      fund 1 c-10: a cash row with no class text: category cash, source role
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
        ('0000000001', 'c-10', 'category', 'cash', 'one_source', 'role', 'untested', null)
    ) t(cik, context_id, field, value, status, source, grade, held_summary)
)

select e.cik, e.context_id, e.field, 'read row differs from the expectation' as problem
from expect e
left join r on r.cik = e.cik and r.context_id = e.context_id and r.field = e.field
where r.cik is null or r.value is distinct from e.value or r.status is distinct from e.status or r.source is distinct from e.source
   or r.grade is distinct from e.grade or r.held_summary is distinct from e.held_summary
union all
select '0000000001', 'c-27', 'read_by', 'not read after corrections'
where not exists (select 1 from {{ ref('int_text_class_position') }}
                  where cik = '0000000001' and context_id = 'c-27' and read_by = 'corrected_page')
union all
select '0000000003', '-', 'finding', 'no cell_differs_from_heading finding with two positions'
where not exists (select 1 from {{ ref('int_text_class_finding') }}
                  where cik = '0000000003' and constraint_name = 'cell_differs_from_heading' and positions = 2)
