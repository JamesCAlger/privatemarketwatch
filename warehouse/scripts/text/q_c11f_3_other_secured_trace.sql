-- C11 fix round 1, minor 8: the positions where any page source (int_text_class_source) states the lien other_secured, all quarters, published
-- or not: what lien the read published, whether the position is in cmp_class, and its lien_position result there
with s as (
    select distinct accession, context_id from int_text_class_source where field = 'lien' and value = 'other_secured'
)
select coalesce(r.is_published, false) published, r.value as lien_read, r.status, c.result, coalesce(c.cause, c.not_compared, '-') cause,
    c.value_production, count(*) positions
from s
left join int_text_class_read r on r.accession = s.accession and r.context_id = s.context_id and r.field = 'lien'
left join cmp_class c on c.accession = s.accession and c.context_id = s.context_id and c.field = 'lien_position'
group by all
order by positions desc
