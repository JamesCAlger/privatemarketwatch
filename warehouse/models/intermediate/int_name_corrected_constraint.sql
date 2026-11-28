-- Text slice L final fix wave (2026-11-28, controller ruling 34): the name checks on the ONE published basis, the one after corrections.
-- One row per (accession, context_id, constraint_name) for every position published after corrections (int_row_corrected is_published).
-- It sits downstream of the corrections (it reads int_name_corrected), so it is not part of the text read; the read's constraints
-- (int_text_name_constraint) stay on the positions with a printed row, which the read can see.
--   N2_issuer_present_corrected  hard: the position has an issuer after corrections (int_name_corrected, field issuer, value not null).
--                                The hard constraint N2 is TESTED here (tests/int_name_corrected_n2.sql, warn, ceiling 0): this basis
--                                holds every published position, the page basis holds those with a printed row only.
--   whole_label_no_page_row      flag: a position with no printed row whose issuer is the whole-label fallback (int_name_corrected reason
--                                no_page_row_whole_label). Not applicable where the position has a printed row. A failure is listed (a
--                                finding of its own, int_name_corrected_finding) and is an owner question: publish the whole label, or
--                                leave the name empty until that fund's rule reads the label. It changes no value.
-- Columns as int_text_name_constraint: kind (hard, flag); result (pass, fail, not_applicable); reason; part; value; value_source;
-- value_rule_id (the rule that gave the value); covering_rule_id (the fund label rule that covers the label's date, for an unparsed label);
-- correction_id (where a correction set the issuer).
-- A pass is consistency with the rules, not correctness. No page was read by a person.
with pos as (
    select accession, context_id, cik, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, iss as (
    select * from {{ ref('int_name_corrected') }} where field = 'issuer'
)

, cover as (
    select accession, context_id, covering_rule_id from {{ ref('int_label_outcome') }}
)

, n2 as (
    select p.accession, p.context_id, p.cik, p.report_date
        , 'N2_issuer_present_corrected' as constraint_name, 'hard' as kind
        , case when i.value is not null then 'pass' else 'fail' end as result
        , case when i.value is null then coalesce(i.reason, 'no issuer row') end as reason
        , 'issuer' as part, i.value
        , case when i.correction_id is not null then 'correction' else i.source_read end as value_source
        , i.rule_id_read as value_rule_id, c.covering_rule_id, i.correction_id
    from pos p
    left join iss i on i.accession = p.accession and i.context_id = p.context_id
    left join cover c on c.accession = p.accession and c.context_id = p.context_id
)

, wl as (
    select p.accession, p.context_id, p.cik, p.report_date
        , 'whole_label_no_page_row' as constraint_name, 'flag' as kind
        , case when coalesce(i.has_page_row, true) then 'not_applicable'
               when i.reason = 'no_page_row_whole_label' then 'fail' else 'pass' end as result
        , case when i.reason = 'no_page_row_whole_label' then 'whole label, no printed row: ' || coalesce(i.label_unparsed_reason, '') end
            as reason
        , 'issuer' as part, i.value
        , case when i.correction_id is not null then 'correction' else i.source_read end as value_source
        , i.rule_id_read as value_rule_id, c.covering_rule_id, i.correction_id
    from pos p
    left join iss i on i.accession = p.accession and i.context_id = p.context_id
    left join cover c on c.accession = p.accession and c.context_id = p.context_id
)

select * from n2
union all by name
select * from wl
