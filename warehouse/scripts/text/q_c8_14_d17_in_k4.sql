-- the 166 D17 unit-count principals against K4 after ruling 27: result and reason
with g1 as (select distinct accession, context_id from cmp_amount where basis = 'published' and field = 'principal_amount' and cause = 'owner_review')
select k.result, coalesce(k.reason,'-') reason, count(*) n from g1 join int_text_class_constraint k using (accession, context_id) where k.constraint_name='K4' group by all
