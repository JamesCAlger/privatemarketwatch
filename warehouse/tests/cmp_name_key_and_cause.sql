-- cmp_name: one row per (accession, context_id, field); two fields (issuer, instrument_text) for every published row cmp_row_set has on
-- both sides (outside the excluded quarters); the result from its list; a cause from the closed list exactly on the rows that differ or
-- are empty here, and none on the others; the cause is one of the tests that hold (tests_matched) and not_yet_explained only where no test
-- holds; an old_wrong row names its pattern; the value of this layer equals int_name_corrected's (the comparison changes no value);
-- an equal row has the same characters on both sides.
with expected as (
    select c.accession, c.context_id
    from {{ ref('cmp_row_set') }} c
    where c.side = 'both'
      and c.basis = 'published'
      and not exists (
          select 1 from {{ ref('cmp_excluded_quarter') }} x where x.cik = c.cik and x.report_date = c.report_date
      )
)

select accession, context_id, field, 'duplicate key' as problem
from {{ ref('cmp_name') }}
group by 1, 2, 3
having count(*) > 1
union all
select e.accession, e.context_id, null, 'published row on both sides without two fields'
from expected e
left join {{ ref('cmp_name') }} a on a.accession = e.accession and a.context_id = e.context_id
group by 1, 2
having count(distinct a.field) <> 2
union all
select a.accession, a.context_id, a.field, 'row not published on both sides of cmp_row_set'
from {{ ref('cmp_name') }} a
anti join expected e on e.accession = a.accession and e.context_id = a.context_id
union all
select accession, context_id, field, 'unknown field or result'
from {{ ref('cmp_name') }}
where field not in ('issuer', 'instrument_text')
   or result is null
   or result not in ('equal', 'differ', 'empty_here', 'empty_in_production', 'both_empty')
union all
select accession, context_id, field, 'cause on a row that needs none'
from {{ ref('cmp_name') }}
where result not in ('differ', 'empty_here') and (cause is not null or old_wrong_pattern is not null)
union all
select accession, context_id, field, 'open row without a cause from the list'
from {{ ref('cmp_name') }}
where result in ('differ', 'empty_here')
  and (cause is null
       or cause not in ('convention', 'warehouse_from_correction', 'production_corrected', 'warehouse_whole_label_no_page_row',
                        'production_keeps_row_number_or_marker', 'production_keeps_heading_text',
                        'production_instrument_keeps_rate_text', 'production_keeps_label',
                        'production_instrument_keeps_label_tail', 'old_wrong',
                        'production_cuts_where_page_rule_refuses',
                        'production_instrument_is_withheld_label', 'not_yet_explained'))
union all
select accession, context_id, field, 'refused-cut cause without a page refusal, or a refusal on an old_wrong cut'
from {{ ref('cmp_name') }}
where (cause = 'production_cuts_where_page_rule_refuses' and cut_refusal is null)
   or (cause = 'old_wrong' and old_wrong_pattern <> 'instrument_begins_with_affiliation' and cut_refusal is not null)
union all
select accession, context_id, field, 'warehouse_whole_label_no_page_row without a whole-label issuer on a position with no printed row'
from {{ ref('cmp_name') }}
where cause = 'warehouse_whole_label_no_page_row' and issuer_reason is distinct from 'no_page_row_whole_label'
union all
select accession, context_id, field, 'cause is not one of the tests that hold'
from {{ ref('cmp_name') }}
where cause is not null and cause <> 'not_yet_explained' and not contains(',' || coalesce(tests_matched, '') || ',', ',' || cause || ',')
union all
select accession, context_id, field, 'not_yet_explained although a test holds'
from {{ ref('cmp_name') }}
where cause = 'not_yet_explained' and coalesce(tests_matched, '') <> ''
union all
select accession, context_id, field, 'old_wrong without its pattern, or a pattern without old_wrong'
from {{ ref('cmp_name') }}
where coalesce(cause = 'old_wrong', false) is distinct from (old_wrong_pattern is not null)
union all
select a.accession, a.context_id, a.field, 'value differs from int_name_corrected'
from {{ ref('cmp_name') }} a
left join {{ ref('int_name_corrected') }} n
    on n.accession = a.accession and n.context_id = a.context_id and n.field = a.field
where a.value_new is distinct from n.value
union all
select accession, context_id, field, 'equal row with different text'
from {{ ref('cmp_name') }}
where result = 'equal' and value_new is distinct from value_production
