-- Text slice L task L7: the constraint table is complete and agrees with the models it references. Ceiling 0 for each:
--   duplicate key             two rows for one (accession, context_id, constraint_name)
--   position lacks a constraint  a published position without one row for each of N2 to N10
--   label lacks N1            a label of int_label without an N1 row
--   fail without reason       a failed row with no reason (a held row would say nothing)
--   N4 or N5 fail count differs  the N4 failures are not the N4 held rows (same positions), or the N5 failures are not the N5 held rows
--   N8 not an N4 failure      an N8 failure on a position that is not an N4 failure (N8 is the N4 comparison on carried positions)
--   N8 on a position not carried  an N8 row with a result other than not_applicable on a position whose issuer was not carried
--   N6 and N7 on one text     a position applicable to both N6 and N7 (N7 needs equity words and NO debt word, N6 needs a debt word)
-- One scan of the table builds one row per position (a narrow aggregate); the joins are then on that aggregate (the first version joined the
-- 750,000-row table to itself and took 327 seconds).
with per_pos as (
    select accession, context_id
        , count(*) as n_rows
        , count(distinct constraint_name) as n_constraints
        , bool_or(constraint_name = 'N1_label_rebuild') as has_n1
        , bool_or(constraint_name = 'N2_issuer_present') as has_n2
        , bool_or(constraint_name = 'N4_issuer_page_label' and result = 'fail') as n4_fail
        , bool_or(constraint_name = 'N8_carried_issuer_label' and result = 'fail') as n8_fail
        , bool_or(constraint_name = 'N8_carried_issuer_label' and result <> 'not_applicable') as n8_evaluated
        , bool_or(constraint_name = 'N6_debt_instrument_facts' and result <> 'not_applicable') as n6_evaluated
        , bool_or(constraint_name = 'N7_equity_instrument_no_spread' and result <> 'not_applicable') as n7_evaluated
        , count(*) filter (where result = 'fail' and reason is null) as fails_without_reason
    from {{ ref('int_text_name_constraint') }}
    group by 1, 2
)

select accession, context_id, 'duplicate key' as problem from per_pos where n_rows <> n_constraints
union all
select accession, context_id, 'position lacks a constraint' from per_pos
where has_n2 and n_constraints - (case when has_n1 then 1 else 0 end) <> 9
union all
select c.accession, c.context_id, 'position lacks a constraint'
from {{ ref('int_page_name_cell') }} c
anti join per_pos p on p.accession = c.accession and p.context_id = c.context_id and p.has_n2
union all
select l.accession, l.context_id, 'label lacks N1'
from {{ ref('int_label') }} l
anti join per_pos p on p.accession = l.accession and p.context_id = l.context_id and p.has_n1
union all
select accession, context_id, 'fail without reason' from per_pos where fails_without_reason > 0
union all
select coalesce(c.accession, h.accession), coalesce(c.context_id, h.context_id), 'N4 or N5 fail count differs'
from (
    select accession, context_id, constraint_name from {{ ref('int_text_name_constraint') }}
    where result = 'fail' and constraint_name in ('N4_issuer_page_label', 'N5_instrument_page_label')
) c
full join (
    select accession, context_id, constraint_name from {{ ref('int_text_name_held') }}
    where constraint_name in ('N4_issuer_page_label', 'N5_instrument_page_label')
) h on h.accession = c.accession and h.context_id = c.context_id and h.constraint_name = c.constraint_name
where c.accession is null or h.accession is null
union all
select accession, context_id, 'N8 not an N4 failure' from per_pos where n8_fail and not n4_fail
union all
select p.accession, p.context_id, 'N8 on a position not carried'
from per_pos p
join {{ ref('int_page_name_cell') }} c on c.accession = p.accession and c.context_id = p.context_id
where p.n8_evaluated and c.issuer_origin is distinct from 'carried'
union all
select accession, context_id, 'N7 and N6 on one text' from per_pos where n6_evaluated and n7_evaluated
