-- Text slice L task L5 (plan item K4 as in slice R), extended in task L7: one finding per (fund, constraint, page rule, label rule) over
-- the held values of int_text_name_held (N4 and N5 disagreements; N1, N2, N3, N6, N7, N9, N10 failures). One row per finding_id.
-- A held row is in exactly one finding (tests/int_text_name_held_finding_complete.sql); N8 failures are listed under N4, not here.
--
-- finding_id: the first 16 hex characters of md5(cik | constraint_name | page_rule_key | label_rule_key). The keys are stable
-- (rule_id hashes the rule's evidence, dates and examples, and changes with them): the page rule's key hashes fund, table
-- signature, issuer and instrument column, carry and separator; the label rule's key hashes fund, pattern and part names (the
-- global default is its own key). No count, date, filing, position or row order enters the id: the id is a function of its
-- group key alone (tests/int_text_name_finding_ids_stable.sql recomputes it from the sorted inputs and compares).
-- Task L7, the key of a constraint with no rule of its own. A disagreement (N4, N5) has two rules, a page rule and a label rule, and
-- both enter the key. N6, N7 and N10 have no rule: they test a published text, so the key is the rule that gave that text, in the slot
-- of its origin: page rule key where the page gave the value, label rule key where the label did, and the literal 'none' in the other
-- slot. N9 is the label's: the label rule that covers the label (the rule that cut the head, or, for a label whose head could not be
-- cut, the rule that covers its date); page slot 'none'. N1 is the label rule that read the label, page slot 'none'. N2 and N3 are the
-- page rule that read the cell, label slot 'none'. So one finding is one (fund, constraint, rule that produced the tested text).
-- positions; kinds as counts per difference_kind; first/last_report_date; example_keys: three smallest keys
-- (accession|context_id); example: the label value and the page value of the smallest key (N4, N5), or the tested value and the
-- detail (the others).
-- reasons: the distinct failure reasons of the group, sorted. n_fair_value_not_positive: positions whose fair value fact is at or below
-- zero (N6, N7). note: what the owner should know about that constraint's findings (a fixed text per constraint).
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
    select h.*
        , case when h.page_rule_id is null then 'none' else coalesce(pk.rule_key, h.page_rule_id) end as page_rule_key
        , case when h.rule_id is null then 'none' else coalesce(lk.rule_key, h.rule_id) end as label_rule_key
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
    , min_by(case when difference_kind is not null then 'label=' || value || ' page=' || page_value
                  else 'value=' || coalesce(value, '') || ' detail=' || coalesce(detail, '') end, pos_key) as example
    , count(*) filter (where difference_kind = 'case_only') as n_case_only
    , count(*) filter (where difference_kind = 'punctuation_only') as n_punctuation_only
    , count(*) filter (where difference_kind = 'label_longer') as n_label_longer
    , count(*) filter (where difference_kind = 'page_longer') as n_page_longer
    , count(*) filter (where difference_kind = 'different') as n_different
    , list(distinct reason order by reason) filter (where reason is not null) as reasons
    , count(*) filter (where fair_value_not_positive) as n_fair_value_not_positive
    , case constraint_name
        when 'N1_label_rebuild' then 'Hard (warn in this slice). A part of the label dropped text.'
        when 'N2_issuer_present' then 'Hard (warn in this slice). A published position with no issuer from either source.'
        when 'N3_page_part_source' then 'Hard (warn in this slice). A page issuer carried from a row that is not above it, in its schedule, with facts.'
        when 'N4_issuer_page_label' then 'Flag. Page issuer and label issuer differ; the page value is published, the label value is held. Every disagreement is listed.'
        when 'N5_instrument_page_label' then 'Flag. Page instrument and label instrument differ; the page value is published, the label value is held.'
        when 'N6_debt_instrument_facts' then 'Flag. Debt words in the instrument text and no principal, rate or spread on the row. Rows whose fair value is not above zero (n_fair_value_not_positive) are consistent with an unfunded commitment line, which is not proven (a written-down loan has the same fair value): kept, not dropped, with the count that have a funded sibling line in the baseline. The rest are for a person to judge.'
        when 'N7_equity_instrument_no_spread' then 'Flag. Equity words only in the instrument text and a spread on the row. A preferred equity with a PIK spread is legitimate: listed, slice C decides what a spread on equity means.'
        when 'N9_head_is_headings' then 'Flag. The label head does not equal the headings printed above (head_not_cut, head_brand_not_found: no cut guessed, the label is read whole) or was cut where the heading is the start of the legal name (over_cut).'
        when 'N10_issuer_text_clean' then 'Flag. The published issuer text has no letter, holds a bracketed footnote number inside it, or holds an affiliation word. Listed, not changed: a bracket or word can be part of a real name.'
      end as note
from keyed
group by cik, constraint_name, page_rule_key, label_rule_key
