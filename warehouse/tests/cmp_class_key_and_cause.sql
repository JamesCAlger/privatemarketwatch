-- Text slice C task C11: cmp_class has one row per (accession, context_id, field); six fields for every position int_class_corrected holds and
-- nothing else; a result from its list; a cause from the closed list exactly on the differ, empty_here and empty_in_production rows and on no
-- other; the cause is one of the tests that hold (tests_matched) and not_yet_explained only where none holds; not_compared exactly on the rows
-- not in production; a page_sources_agree_production_differs row (old_wrong until the final fix wave) has a category that two page sources agree on (status agree or refined); this layer's value is
-- int_class_corrected's ('(empty)' read as empty); an equal row has the same value on both sides. Ceiling 0 (error).
select accession, context_id, field, 'duplicate key' as problem
from {{ ref('cmp_class') }}
group by 1, 2, 3
having count(*) > 1
union all
select k.accession, k.context_id, k.field, 'row of int_class_corrected missing'
from {{ ref('int_class_corrected') }} k
anti join {{ ref('cmp_class') }} c on c.accession = k.accession and c.context_id = k.context_id and c.field = k.field
union all
select c.accession, c.context_id, c.field, 'row not in int_class_corrected'
from {{ ref('cmp_class') }} c
anti join {{ ref('int_class_corrected') }} k on k.accession = c.accession and k.context_id = c.context_id and k.field = c.field
union all
select accession, context_id, field, 'unknown result'
from {{ ref('cmp_class') }}
where result is null
   or result not in ('equal', 'differ', 'empty_here', 'empty_in_production', 'both_empty', 'not_in_production')
union all
select accession, context_id, field, 'cause on a row that needs none, or none on a row that needs one'
from {{ ref('cmp_class') }}
where (result in ('differ', 'empty_here', 'empty_in_production')) is distinct from (cause is not null)
union all
select accession, context_id, field, 'cause is not one of the tests that hold'
from {{ ref('cmp_class') }}
where cause is not null and cause <> 'not_yet_explained' and not contains(',' || coalesce(tests_matched, '') || ',', ',' || cause || ',')
union all
select accession, context_id, field, 'not_yet_explained although a test holds'
from {{ ref('cmp_class') }}
where cause = 'not_yet_explained' and coalesce(tests_matched, '') <> ''
union all
select accession, context_id, field, 'not_compared on a compared row, or missing on a row not in production'
from {{ ref('cmp_class') }}
where (result = 'not_in_production') is distinct from (not_compared is not null)
union all
select accession, context_id, field, 'page_sources_agree_production_differs without two agreeing page sources'
from {{ ref('cmp_class') }}
where cause = 'page_sources_agree_production_differs' and (category_status not in ('agree', 'refined') or category_status is null)
union all
select c.accession, c.context_id, c.field, 'value differs from int_class_corrected'
from {{ ref('cmp_class') }} c
join {{ ref('int_class_corrected') }} k on k.accession = c.accession and k.context_id = c.context_id and k.field = c.field
where c.value_here is distinct from nullif(k.value, '(empty)')
union all
select accession, context_id, field, 'equal row with different values'
from {{ ref('cmp_class') }}
where result = 'equal' and value_here is distinct from value_production
