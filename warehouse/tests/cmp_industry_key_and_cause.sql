-- Text slice I task I7: cmp_industry has one row per (accession, context_id, field); six fields for every position int_industry_corrected
-- holds and nothing else; a cause from the closed list exactly on the differ, only_here, only_production and not_compared rows and on no
-- other; production_no_row exactly on the not_compared rows, and not_compared (the reason) exactly there; any other cause is one of the
-- tests that hold (tests_matched) and not_yet_explained only where none holds; this layer's text values are int_industry_corrected's;
-- an agree row has the same value on both sides; cause_detail exactly on production_company_value_not_reproduced rows and equal to the
-- company lookup outcome (fix round 1). Ceiling 0 (error).
select accession, context_id, field, 'duplicate key' as problem
from {{ ref('cmp_industry') }}
group by 1, 2, 3
having count(*) > 1
union all
select k.accession, k.context_id, f.field, 'position of int_industry_corrected missing a field'
from {{ ref('int_industry_corrected') }} k
cross join (values ('industry_text'), ('industry_filled'), ('sector'), ('industry_group'), ('sub_industry'), ('company_sector')) f(field)
anti join {{ ref('cmp_industry') }} c on c.accession = k.accession and c.context_id = k.context_id and c.field = f.field
union all
select c.accession, c.context_id, c.field, 'row not in int_industry_corrected'
from {{ ref('cmp_industry') }} c
anti join {{ ref('int_industry_corrected') }} k on k.accession = c.accession and k.context_id = c.context_id
union all
select accession, context_id, field, 'cause on a row that needs none, or none on a row that needs one'
from {{ ref('cmp_industry') }}
where (status in ('differ', 'only_here', 'only_production', 'not_compared')) is distinct from (cause is not null)
union all
select accession, context_id, field, 'production_no_row not exactly on the not_compared rows'
from {{ ref('cmp_industry') }}
where (status = 'not_compared') is distinct from coalesce(cause = 'production_no_row', false)
   or (status = 'not_compared') is distinct from (not_compared is not null)
union all
select accession, context_id, field, 'cause is not one of the tests that hold'
from {{ ref('cmp_industry') }}
where cause not in ('not_yet_explained', 'production_no_row') and not contains(',' || coalesce(tests_matched, '') || ',', ',' || cause || ',')
union all
select accession, context_id, field, 'not_yet_explained although a test holds'
from {{ ref('cmp_industry') }}
where cause = 'not_yet_explained' and coalesce(tests_matched, '') <> ''
union all
select c.accession, c.context_id, c.field, 'text value differs from int_industry_corrected'
from {{ ref('cmp_industry') }} c
join {{ ref('int_industry_corrected') }} k on k.accession = c.accession and k.context_id = c.context_id
where (c.field = 'industry_text' and c.value_here is distinct from nullif(trim(k.industry_text), ''))
   or (c.field = 'industry_filled' and c.value_here is distinct from nullif(trim(k.industry_filled), ''))
union all
select accession, context_id, field, 'agree row with different values'
from {{ ref('cmp_industry') }}
where status = 'agree' and value_here is distinct from value_production
union all
select accession, context_id, field, 'cause_detail not exactly on production_company_value_not_reproduced, or not the lookup outcome'
from {{ ref('cmp_industry') }}
where coalesce(cause = 'production_company_value_not_reproduced', false) is distinct from (cause_detail is not null)
   or (cause_detail = 'hit_other_value' and company_status <> 'hit')
   or (cause_detail = 'no_cache_entry' and company_status <> 'no_cache_entry')
