-- Text slice L task L5 (plan item K4 as in slice R): one finding per (fund, constraint, page rule, label rule) over the held
-- label values (N4 issuer, N5 instrument). One row per finding_id. A disagreement has two rules (the page rule that read the
-- cell and the label rule that cut the label); both enter the key, so a disagreement belongs to exactly one finding.
--
-- finding_id: the first 16 hex characters of md5(cik | constraint_name | page_rule_key | label_rule_key). The keys are stable
-- (rule_id hashes the rule's evidence, dates and examples, and changes with them): the page rule's key hashes fund, table
-- signature, issuer and instrument column, carry and separator; the label rule's key hashes fund, pattern and part names (the
-- global default is its own key). No count, date, filing, position or row order enters the id: the id is a function of its
-- group key alone (tests/int_text_name_finding_ids_stable.sql recomputes it from the sorted inputs and compares).
-- positions; kinds as counts per difference_kind; first/last_report_date; example_keys: three smallest keys
-- (accession|context_id); example: the label value and the page value of the smallest key.
with held as (
    select h.*, h.accession || '|' || h.context_id as pos_key
    from {{ ref('int_text_name_held') }} h
)

, page_key as (
    select rule_id, left(md5(concat_ws('|', cik, table_signature, issuer_column, coalesce(instrument_column, ''), carry,
        coalesce(cut_separator, ''))), 16) as rule_key
    from {{ ref('int_page_name_rule') }}
)

, label_key as (
    select rule_id, left(md5(concat_ws('|', cik, coalesce(json_extract_string(parameter, '$.pattern'), ''),
        coalesce(cast(json_extract(parameter, '$.parts') as varchar), ''))), 16) as rule_key
    from {{ ref('stg_reading_rule') }}
    where action = 'label_split'
    union all
    select rule_id, rule_id from {{ ref('label_split_default') }}
)

, keyed as (
    select h.*, coalesce(pk.rule_key, h.page_rule_id) as page_rule_key, coalesce(lk.rule_key, h.rule_id) as label_rule_key
    from held h
    left join page_key pk on pk.rule_id = h.page_rule_id
    left join label_key lk on lk.rule_id = h.rule_id
)

select
    left(md5(cik || '|' || constraint_name || '|' || page_rule_key || '|' || label_rule_key), 16) as finding_id
    , cik
    , constraint_name
    , page_rule_key
    , label_rule_key
    , min(page_rule_id) as page_rule_id
    , min(rule_id) as label_rule_id
    , count(distinct pos_key) as positions
    , min(report_date) as first_report_date
    , max(report_date) as last_report_date
    , array_slice(list(distinct pos_key order by pos_key), 1, 3) as example_keys
    , min_by('label=' || value || ' page=' || page_value, pos_key) as example
    , count(*) filter (where difference_kind = 'case_only') as n_case_only
    , count(*) filter (where difference_kind = 'punctuation_only') as n_punctuation_only
    , count(*) filter (where difference_kind = 'label_longer') as n_label_longer
    , count(*) filter (where difference_kind = 'page_longer') as n_page_longer
    , count(*) filter (where difference_kind = 'different') as n_different
from keyed
group by cik, constraint_name, page_rule_key, label_rule_key
