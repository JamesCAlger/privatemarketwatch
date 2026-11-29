-- Text slice L task L5: the name read is keyed once and every value says where it came from. Ceiling 0 for each problem:
--   keyed twice             two rows for one (accession, context_id, part, level)
--   page without page rule  source page and rule_id not a label_source rule (int_page_name_rule)
--   label without label rule  source label and rule_id not a label_split rule, the global default or a label part pattern
--   value empty             value null or empty
--   status and source       status label_only with source page, or page_only / agree / differ with source label
--   differ without kind     status differ and no difference_kind, or a kind on another status
--   grade above evidence    grade checked on a row that is not an agreement of the two sources
select accession, context_id, part, 'keyed twice' as problem
from {{ ref('int_text_name_read') }} group by accession, context_id, part, coalesce(level, -1) having count(*) > 1
union all
select r.accession, r.context_id, r.part, 'page without page rule'
from {{ ref('int_text_name_read') }} r
anti join {{ ref('int_page_name_rule') }} p on p.rule_id = r.rule_id
where r.source = 'page'
union all
select r.accession, r.context_id, r.part, 'label without label rule'
from {{ ref('int_text_name_read') }} r
where r.source = 'label'
  and r.rule_id not in (select rule_id from {{ ref('stg_reading_rule') }})
  and r.rule_id not in (select rule_id from {{ ref('label_split_default') }})
  and r.rule_id not in (select pattern_id from {{ ref('label_part_pattern') }})
union all
select accession, context_id, part, 'value empty'
from {{ ref('int_text_name_read') }} where value is null or trim(value) = ''
union all
select accession, context_id, part, 'status and source'
from {{ ref('int_text_name_read') }}
where (status = 'label_only') <> (source = 'label')
union all
select accession, context_id, part, 'differ without kind'
from {{ ref('int_text_name_read') }}
where (status = 'differ') <> (difference_kind is not null)
union all
select accession, context_id, part, 'grade above evidence'
from {{ ref('int_text_name_read') }}
where grade = 'checked' and status <> 'agree'
