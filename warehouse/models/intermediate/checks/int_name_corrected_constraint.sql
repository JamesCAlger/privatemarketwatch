-- Text slice L final fix wave (2026-11-28, controller ruling 34): the name checks on the ONE published basis, the one after corrections.
-- One row per (accession, context_id, constraint_name) for every position published after corrections (int_row_corrected is_published).
-- It sits downstream of the corrections (it reads int_name_corrected), so it is not part of the text read; the read's constraints
-- (int_text_name_constraint) stay on the positions with a printed row, which the read can see.
--   N2_issuer_present_corrected  hard: the position has an issuer after corrections (int_name_corrected, field issuer, value not null).
--                                Source and rule describe the final issuer. A typed correction is identified by correction_id.
--                                The hard constraint N2 is TESTED here (tests/int_name_corrected_n2.sql; an error since text slice C task C1): this basis
--                                holds every published position, the page basis holds those with a printed row only.
--   whole_label_no_page_row      flag: a position with no printed row whose issuer is the whole-label fallback (int_name_corrected reason
--                                no_page_row_whole_label). Not applicable where the position has a printed row. A failure is listed (a
--                                finding of its own, int_name_corrected_finding) and is an owner question: publish the whole label, or
--                                leave the name empty until that fund's rule reads the label. It changes no value.
--                                L11 part B: also a position whose printed row was found after corrections and whose page gives no
--                                issuer, so the whole label is the value (reason after_corrections_whole_label). Not applicable where the
--                                read has the position (page_row_found_by read).
--   N4_issuer_page_label_corrected, N5_instrument_page_label_corrected  (L11 part B) flag: for a position whose printed row was found
--                                after corrections (int_name_corrected page_row_found_by after_corrections), the page value against the
--                                label's value of the field, compared as the read compares them (macro name_difference): pass where they
--                                are equal, fail with the difference kind as reason, not applicable where either is missing or the read
--                                has the position (its N4 and N5 are int_text_name_constraint's and int_text_name_held's). value is the
--                                page value, detail the label value (held beside the field, never published), page_rule_id and
--                                other_rule_id the two rules. A correction on the position does not change the comparison (the page and
--                                the label are both read as filed).
--                                L11 fix round 1 (controller ruling 38, as on the read): not applicable with reason label_unparsed_listed
--                                where the label value is the whole-label fallback (int_name_corrected label_unparsed_reason not null: no
--                                rule read the label). The row stays visible; such a position is a unit of int_name_corrected_listing.
-- Columns as int_text_name_constraint: kind (hard, flag); result (pass, fail, not_applicable); reason; part; value; value_source;
-- value_rule_id (the rule that gave the value); covering_rule_id (the fund label rule that covers the label's date, for an unparsed label);
-- correction_id (where a correction set the issuer); page_rule_id, other_rule_id, detail (N4 and N5 _corrected only, else null).
-- A pass is consistency with the rules, not correctness. No page was read by a person.
with pos as (
    select accession, context_id, cik, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, iss as (
    select *
        , case when correction_id is not null then 'correction'
               when reason = 'after_corrections_page' then 'page' else source_read end as value_source
        , case when correction_id is not null then null
               when reason = 'after_corrections_page' then page_rule_id else rule_id_read end as value_rule_id
    from {{ ref('int_name_corrected') }}
    where field = 'issuer'
)

, ins as (
    select * from {{ ref('int_name_corrected') }} where field = 'instrument_text'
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
        , i.value_source, i.value_rule_id, c.covering_rule_id, i.correction_id
    from pos p
    left join iss i on i.accession = p.accession and i.context_id = p.context_id
    left join cover c on c.accession = p.accession and c.context_id = p.context_id
)

, wl as (
    select p.accession, p.context_id, p.cik, p.report_date
        , 'whole_label_no_page_row' as constraint_name, 'flag' as kind
        , case when coalesce(i.page_row_found_by = 'read', true) and coalesce(i.has_page_row, true) then 'not_applicable'
               when i.reason in ('no_page_row_whole_label', 'after_corrections_whole_label') then 'fail' else 'pass' end as result
        , case when i.reason in ('no_page_row_whole_label', 'after_corrections_whole_label')
               then 'whole label, ' || case when i.has_page_row then 'page row found after corrections gives no issuer'
                                            else 'no printed row' end || ': ' || coalesce(i.label_unparsed_reason, '') end
            as reason
        , 'issuer' as part, i.value
        , i.value_source, i.value_rule_id, c.covering_rule_id, i.correction_id
    from pos p
    left join iss i on i.accession = p.accession and i.context_id = p.context_id
    left join cover c on c.accession = p.accession and c.context_id = p.context_id
)

, page_label as (
    -- L11 part B: the page against the label, as the read compares them (macro name_difference on the two normalised values), for the
    -- positions whose printed row was found after corrections only; the read lists the others (int_text_name_held N4, N5)
    select p.accession, p.context_id, p.cik, p.report_date, n.field, n.page_value, n.label_value, n.page_rule_id, n.label_rule_id
        , n.correction_id, n.page_row_found_by, n.label_unparsed_reason
        , case when n.page_value is not null and n.label_value is not null and n.label_unparsed_reason is not null then 'not_compared'
               when n.page_value is not null and n.label_value is not null
               then {{ name_difference('n.page_value', 'n.label_value') }} end as comparison
    from pos p
    join {{ ref('int_name_corrected') }} n on n.accession = p.accession and n.context_id = p.context_id
)

, n45 as (
    select l.accession, l.context_id, l.cik, l.report_date
        , case l.field when 'issuer' then 'N4_issuer_page_label_corrected' else 'N5_instrument_page_label_corrected' end
            as constraint_name
        , 'flag' as kind
        , case when coalesce(l.page_row_found_by, '') <> 'after_corrections' or l.comparison is null then 'not_applicable'
               when l.comparison = 'not_compared' then 'not_applicable'
               when l.comparison = 'agree' then 'pass' else 'fail' end as result
        , case when l.page_row_found_by = 'after_corrections' and l.comparison = 'not_compared' then 'label_unparsed_listed'
               when l.page_row_found_by = 'after_corrections' and l.comparison <> 'agree' then l.comparison end as reason
        , l.field as part, l.page_value as value
        , 'page' as value_source, l.page_rule_id as value_rule_id, c.covering_rule_id, l.correction_id
        , l.page_rule_id, l.label_rule_id as other_rule_id, l.label_value as detail
    from page_label l
    left join cover c on c.accession = l.accession and c.context_id = l.context_id
)

, n45_all as (
    -- one row per published position and field, also where int_name_corrected has no row of that field
    select p.accession, p.context_id, p.cik, p.report_date, f.constraint_name, f.part
    from pos p
    cross join (values ('N4_issuer_page_label_corrected', 'issuer'), ('N5_instrument_page_label_corrected', 'instrument_text'))
        f(constraint_name, part)
)

select * from n2
union all by name
select * from wl
union all by name
select a.accession, a.context_id, a.cik, a.report_date, a.constraint_name, 'flag' as kind
    , coalesce(x.result, 'not_applicable') as result, x.reason, a.part, x.value, x.value_source, x.value_rule_id, x.covering_rule_id
    , x.correction_id, x.page_rule_id, x.other_rule_id, x.detail
from n45_all a
left join n45 x on x.accession = a.accession and x.context_id = a.context_id and x.constraint_name = a.constraint_name
