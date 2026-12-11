-- Text slice L task L6 (2026-11-28): the label_unparsed units of the name worklist, one row per unit_key. Split from int_text_name_worklist so
-- that the bundle (int_text_name_bundle) reads the units WITHOUT any ancestor that holds the printed page: this model reads the label models
-- only (int_text_name_unit_member). Columns as in int_text_name_worklist (unit_kind label_unparsed): unit_key, key_a the unparsed reason,
-- key_b the covering rule, family, rows_in_unit, distinct_texts, first_report_date, last_report_date, quarters, proposable, proposal_kind,
-- why_not. A unit is proposable when its reason is no_fit: no rule covers the label's fit, so a new rule that fits it changes the outcome. For the
-- other reasons the fund rule that covers the date also fits the label, and a second rule that fits would make it ambiguous.
select
    unit_key
    , 'label_unparsed' as unit_kind
    , cik
    , reason as key_a
    , coalesce(covering_rule_id, '') as key_b
    , family
    , count(*) as rows_in_unit
    , count(distinct core) as distinct_texts
    , min(report_date) as first_report_date
    , max(report_date) as last_report_date
    , string_agg(distinct cast(report_date as varchar), ',' order by cast(report_date as varchar)) as quarters
    , reason = 'no_fit' as proposable
    , case when reason = 'no_fit' then 'label_split' end as proposal_kind
    , case when reason = 'no_fit' then null
           when reason in ('head_not_cut', 'head_brand_not_found', 'part_spans_decoration')
                then 'a fund rule covers the date and also fits the label; a second rule that fits it would make it ambiguous, so only a change to that rule can read it'
           else 'no rule proposal changes this reason' end as why_not
from {{ ref('int_text_name_unit_member') }}
group by unit_key, cik, reason, covering_rule_id, family
