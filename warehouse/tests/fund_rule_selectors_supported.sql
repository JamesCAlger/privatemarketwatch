-- Fund rules (rule_class fund_rule, from a wrapper's reading_rules) name selectors their action reads, and only those.
-- A selector a model does not read would be ignored, so the rule would apply more widely than written.
--   concept_is_fair_value, concept_is_cost,       : a filer, concept namespace and local name; accession and dates optional
--   concept_is_term_fact
--   subtotal_on_fair_value                       : a filer; dates optional; no selector
--   position_without_term_fact                   : a filer and a label pattern; feature optional, one of the closed
--                                                  list int_role_fund_position reads (fair_value_zero); dates
--                                                  optional; never an accession (a rule selects on row features)
--   aggregate_without_term_fact                  : a filer, a label pattern (the words of a position's label) and a
--                                                  parameter (the fund total's label); dates optional; no other
--                                                  selector (read-layer defects 1b, 2026-12-01)
--   set_scope_by_label                           : a filer, a whole label and a scope; accession and dates optional
--   any other action                             : no concept selector and no label pattern
select rule_id, cik, action, 'concept rule needs cik, namespace and local name, and reads no axis, member, label or feature' as problem
from {{ ref('stg_reading_rule') }}
where action in ('concept_is_fair_value', 'concept_is_cost', 'concept_is_term_fact')
  and (cik is null or sel_concept_namespace is null or sel_concept_local is null
       or sel_axis is not null or sel_member is not null or sel_label is not null or sel_feature is not null)
union all
select rule_id, cik, action, 'subtotal_on_fair_value needs cik and takes no selector'
from {{ ref('stg_reading_rule') }}
where action = 'subtotal_on_fair_value'
  and (cik is null or sel_accession is not null or sel_axis is not null or sel_member is not null or sel_label is not null
       or sel_feature is not null or sel_concept_namespace is not null or sel_concept_local is not null)
union all
select rule_id, cik, action, 'position_without_term_fact needs cik and a label pattern, a known feature or none, and no other selector'
from {{ ref('stg_reading_rule') }}
where action = 'position_without_term_fact'
  and (cik is null or sel_label_pattern is null
       or (sel_feature is not null and sel_feature not in ('fair_value_zero'))
       or sel_accession is not null or sel_axis is not null or sel_member is not null or sel_label is not null
       or sel_concept_namespace is not null or sel_concept_local is not null)
union all
select rule_id, cik, action, 'aggregate_without_term_fact needs cik, a label pattern and a parameter, and no other selector'
from {{ ref('stg_reading_rule') }}
where action = 'aggregate_without_term_fact'
  and (cik is null or sel_label_pattern is null or coalesce(parameter, '') = '' or sel_feature is not null
       or sel_accession is not null or sel_axis is not null or sel_member is not null or sel_label is not null
       or sel_concept_namespace is not null or sel_concept_local is not null)
union all
select rule_id, cik, action, 'set_scope_by_label needs cik, a whole label and a scope, and only accepts accession and dates'
from {{ ref('stg_reading_rule') }}
where action = 'set_scope_by_label'
  and (nullif(trim(cik), '') is null or nullif(trim(sel_label), '') is null or nullif(trim(parameter), '') is null
       or sel_axis is not null or sel_member is not null or sel_feature is not null)
union all
select rule_id, cik, action, 'only concept rules read concept selectors'
from {{ ref('stg_reading_rule') }}
where action not in ('concept_is_fair_value', 'concept_is_cost', 'concept_is_term_fact')
  and (sel_concept_namespace is not null or sel_concept_local is not null)
union all
select rule_id, cik, action, 'only position_without_term_fact and aggregate_without_term_fact read a label pattern'
from {{ ref('stg_reading_rule') }}
where action not in ('position_without_term_fact', 'aggregate_without_term_fact') and sel_label_pattern is not null
