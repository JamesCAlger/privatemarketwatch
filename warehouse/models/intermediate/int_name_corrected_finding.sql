-- Text slice L final fix wave (2026-11-28, controller ruling 34): one finding per (fund, constraint, page rule, label rule) over the failed
-- rows of int_name_corrected_constraint (the checks on the published basis after corrections). One row per finding_id. The same form as
-- int_text_name_finding, so a reader can put the two side by side:
-- finding_id   the first 16 hex characters of md5(cik | constraint_name | page_rule_key | label_rule_key). page_rule_key is 'none' where
--              the failed row names no page rule (N2 and the whole-label flag: an N2 failure on a position with a printed row would also
--              be listed in int_text_name_finding's N2), else the key of the page rule (macro name_page_rule_key, the key
--              int_text_name_finding uses; L11 part B: N4 and N5 _corrected, the page against the label on a row found after
--              corrections). label_rule_key is the key (macro name_label_rule_key) of the label rule that gave the compared label value
--              (N4 and N5 _corrected: other_rule_id, as int_text_name_finding keys N4 and N5 on the label value's rule), else of the
--              fund label rule that covers the label's date, else of the rule that gave the value, else 'none'. No count, date, filing,
--              position or row order enters the id (tests/int_name_corrected_finding_complete.sql recomputes it).
-- positions, first/last_report_date, example_keys (three smallest accession|context_id), example (value and reason of the smallest key,
-- and the held label value where there is one), reasons (distinct, sorted), note (fixed text per constraint).
-- A finding is a listing for a person: it changes no value. Consistency, not correctness; no page was read by a person.
with failed as (
    select c.*, c.accession || '|' || c.context_id as pos_key
    from {{ ref('int_name_corrected_constraint') }} c
    where c.result = 'fail'
)

, label_key as (
    {{ name_label_rule_key() }}
)

, page_key as (
    {{ name_page_rule_key() }}
)

, keyed as (
    select f.*
        , case when f.page_rule_id is null then 'none' else coalesce(pk.rule_key, f.page_rule_id) end as page_rule_key
        , coalesce(ko.rule_key, kc.rule_key, kv.rule_key, 'none') as label_rule_key
        , coalesce(f.other_rule_id, f.covering_rule_id, f.value_rule_id) as label_rule_id
    from failed f
    left join page_key pk on pk.rule_id = f.page_rule_id
    left join label_key ko on ko.rule_id = f.other_rule_id
    left join label_key kc on kc.rule_id = f.covering_rule_id
    left join label_key kv on kv.rule_id = f.value_rule_id
)

select
    left(md5(cik || '|' || constraint_name || '|' || page_rule_key || '|' || label_rule_key), 16) as finding_id
    , cik
    , constraint_name
    , page_rule_key
    , label_rule_key
    , min(page_rule_id) as page_rule_id
    , min(label_rule_id) as label_rule_id
    , count(distinct pos_key) as positions
    , min(report_date) as first_report_date
    , max(report_date) as last_report_date
    , array_slice(list(distinct pos_key order by pos_key), 1, 3) as example_keys
    , min_by('value=' || coalesce(value, '') || ' reason=' || coalesce(reason, '') || coalesce(' label=' || detail, ''), pos_key) as example
    , list(distinct reason order by reason) filter (where reason is not null) as reasons
    , case constraint_name
        when 'N2_issuer_present_corrected' then 'Hard (warn in this slice). A position published after corrections with no issuer from the page, the label or a correction.'
        when 'whole_label_no_page_row' then 'Flag. A position a correction made published has no printed row (or its row, found after corrections, gives no issuer), and its label could not be read: the issuer is the whole label, graded untested. Owner question: publish the whole label, or leave the name empty until the fund''s rule reads the label.'
        when 'N4_issuer_page_label_corrected' then 'Flag. A position a correction made published, its printed row found after corrections: page issuer and label issuer differ; the page value is published, the label value is held.'
        when 'N5_instrument_page_label_corrected' then 'Flag. A position a correction made published, its printed row found after corrections: page instrument and label instrument differ; the page value is published, the label value is held.'
      end as note
from keyed
group by cik, constraint_name, page_rule_key, label_rule_key
