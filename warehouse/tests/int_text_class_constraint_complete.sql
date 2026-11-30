-- Text slice C task C8: the class constraint model is complete and has one row per position and constraint. Ceiling 0, error.
--   twice          a position and constraint with more than one row
--   not all        a published read position whose number of rows is not the number of constraints of seed class_constraint
--   missing        a published position of the class read (field category) with no row at all
--   bad result     a result other than pass, fail, not_applicable; or a constraint of kind info with a result other than not_applicable
--                  (an information constraint never fails: owner ruling of the plan)
--   findings       the number of failed positions per fund and constraint is not the sum of that fund's constraint findings
select accession, context_id, 'twice' as problem
from {{ ref('int_text_class_constraint') }}
group by accession, context_id, constraint_name having count(*) > 1
union all
select accession, context_id, 'not all constraints'
from {{ ref('int_text_class_constraint') }}
group by accession, context_id
having count(*) <> (select count(*) from {{ ref('class_constraint') }})
union all
select r.accession, r.context_id, 'missing'
from {{ ref('int_text_class_read') }} r
anti join {{ ref('int_text_class_constraint') }} k on k.accession = r.accession and k.context_id = r.context_id
where r.field = 'category' and r.is_published
union all
select accession, context_id, 'bad result'
from {{ ref('int_text_class_constraint') }}
where result not in ('pass', 'fail', 'not_applicable') or (kind = 'info' and result <> 'not_applicable')
union all
select 'all', f.cik || f.constraint_name, 'findings differ from failed positions'
from (select cik, constraint_name, count(*) as n from {{ ref('int_text_class_constraint') }} where result = 'fail' group by 1, 2) f
full join (select cik, constraint_name, sum(positions) as n from {{ ref('int_text_class_constraint_finding') }} group by 1, 2) g
    on g.cik = f.cik and g.constraint_name = f.constraint_name
where coalesce(f.n, 0) <> coalesce(g.n, 0)
