-- Slice 6 S10a (2026-12-14): one finding per (fund, unsigned class rule key) with candidates: a rule the owner has not signed that
-- would change published values of this fund. Kind owner: it waits for the owner's signature. It closes when the key is signed (the
-- candidates leave int_owner_rule_pending_detail, the finding is no longer produced) or when the owner records "not signed" as a
-- disposition with the reason. One row per finding_id. Listed in macro ledger_finding_sources.
--
-- finding_id   the first 16 hex characters of md5('owner_rule_pending' | cik | rule_key). No position, count or date enters it.
-- seen         rule_key and rule_definition (md5 of the rule's seed rows): a disposition holds while the rule is the same rule,
--              whichever positions it reaches today. Positions and fair value are size, not part of seen (spec 2.3).
-- fields       the fields the key would change; positions distinct positions; field_values rows of the detail
-- first_report_date, last_report_date   the range of the detail rows
-- fair_value_latest  fair value of the finding's positions on the latest report date on which it has a row (latest_report_date)
-- fair_value_all     fair value of its positions summed over every report date
-- example      the smallest key: accession, context, category, field, value before and after
-- Reads int_owner_rule_pending_detail only.
with pos as (
    select
        cik, rule_key, accession, context_id
        , any_value(report_date) as report_date
        , any_value(fair_value) as fair_value
        , any_value(rule_definition) as rule_definition
    from {{ ref('int_owner_rule_pending_detail') }}
    group by all
)

, latest as (
    select cik, rule_key, max(report_date) as latest_report_date from pos group by all
)

, size as (
    select
        p.cik
        , p.rule_key
        , any_value(p.rule_definition) as rule_definition
        , count(*) as positions
        , min(p.report_date) as first_report_date
        , any_value(l.latest_report_date) as latest_report_date
        , coalesce(sum(p.fair_value) filter (where p.report_date = l.latest_report_date), 0) as fair_value_latest
        , coalesce(sum(p.fair_value), 0) as fair_value_all
    from pos p
    join latest l on l.cik = p.cik and l.rule_key = p.rule_key
    group by all
)

, detail as (
    select
        cik
        , rule_key
        , count(*) as field_values
        , list_sort(list(distinct field)) as fields
        , min_by(accession || ' ' || context_id || ' ' || coalesce(category, '') || ' ' || field || ' '
                 || coalesce(cast(value_before as varchar), 'null') || ' -> ' || coalesce(cast(value_after as varchar), 'null')
                 , accession || '|' || context_id || '|' || field) as example
    from {{ ref('int_owner_rule_pending_detail') }}
    group by all
)

select
    left(md5('owner_rule_pending|' || s.cik || '|' || s.rule_key), 16) as finding_id
    , s.cik
    , s.rule_key
    , 'owner' as reason_kind
    , coalesce(s.rule_definition, '') as rule_definition
    , d.fields
    , s.positions
    , d.field_values
    , s.first_report_date
    , s.latest_report_date
    , s.fair_value_latest
    , s.fair_value_all
    , d.example
from size s
join detail d on d.cik = s.cik and d.rule_key = s.rule_key
