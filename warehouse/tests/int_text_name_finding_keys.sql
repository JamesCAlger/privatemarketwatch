-- Text slice L task L5 fix round 1: the finding id rests on two rule keys, and a key must come from a real rule, once. Ceiling 0 for each:
--   page rule fallback   a held row whose page rule id is not a row of int_page_name_rule: the finding would take the raw rule id as its
--                        key (the coalesce in int_text_name_finding), and rule ids change with evidence and dates
--   label rule fallback  the same for the label rule id (a label_split rule of stg_reading_rule, or the global default)
--   page rule fan-out    a page rule id twice in int_page_name_rule (the key join would repeat held rows)
--   label rule fan-out   a label rule id twice in the key source (stg_reading_rule label_split rows and the default), or a rule id that is
--                        both a fund rule and the default
-- Measured 0 for each. The unit test int_text_name_finding_groups_by_rule_key is the evidence that rule rows differing only in id share one
-- key; int_text_name_finding_ids_stable is structural (it recomputes the formula).
select h.accession, h.context_id, 'page rule fallback' as problem
from {{ ref('int_text_name_held') }} h
anti join {{ ref('int_page_name_rule') }} r on r.rule_id = h.page_rule_id
where h.page_rule_id is not null
union all
select h.accession, h.context_id, 'label rule fallback'
from {{ ref('int_text_name_held') }} h
where h.rule_id is not null and h.rule_id not in (select rule_id from {{ ref('stg_reading_rule') }} where action = 'label_split')
  and h.rule_id not in (select rule_id from {{ ref('label_split_default') }})
union all
select rule_id, 'all', 'page rule fan-out'
from {{ ref('int_page_name_rule') }} group by rule_id having count(*) > 1
union all
select rule_id, 'all', 'label rule fan-out'
from (
    select rule_id from {{ ref('stg_reading_rule') }} where action = 'label_split'
    union all
    select rule_id from {{ ref('label_split_default') }}
) group by rule_id having count(*) > 1
