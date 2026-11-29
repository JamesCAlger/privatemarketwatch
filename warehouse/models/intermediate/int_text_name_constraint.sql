-- Text slice L task L7 (2026-11-28): the constraints N1 to N10 on names, one row per (accession, context_id, constraint_name).
-- Follows int_text_rate_constraint. Nothing here changes a value or drops a row: a failure is reported (int_text_name_held,
-- int_text_name_finding) and a person decides. No spine, staging, cmp or mart model reads it (pytest test_text_models_no_production.py).
--
-- Universe. N1 runs on every label of int_label (the labels of unpublished positions too). Every other constraint runs on every
-- published position of int_page_name_cell (one row each, so a constraint that does not apply is a row with result not_applicable).
--
-- Hard constraints (controller ruling 4: dbt severity warn with a stated ceiling in this slice; none blocks anything yet):
--   (Final fix wave, ruling 35: one test per hard constraint, warn, ceiling 0: N1 tests/int_text_name_constraint_n1.sql, N2
--   tests/int_name_corrected_n2.sql on the published basis after corrections, N3 tests/int_text_name_constraint_n3.sql.)
--   N1_label_rebuild         the parts of a label in order, with the gaps, rebuild the label (macro label_part_rebuild_all; true by
--                            construction except that a part that drops characters leaves them in a gap; the case test
--                            int_label_part_rebuild_cases shows the check can fail). Not re-implemented here.
--   N2_issuer_present        every published position WITH A PRINTED ROW has an issuer from some source, page or label (int_text_name_read
--                            has an issuer row). This row feeds the held and finding models; the test of N2 runs on the published basis
--                            after corrections (int_name_corrected_constraint), which also holds the positions with no printed row.
--   N3_page_part_source      a page-read issuer comes from the position's own row, or from a row with facts above it in the same
--                            schedule; and (fix round 1) an instrument text read from the page (origin column or cut) is found in a cell of
--                            the position's own printed row (macro page_name_carry_problems): equal to a cell for an instrument from its own
--                            column, contained in one for a cut (true by construction for a cut; ruling 29b).
--                            Not applicable where the page gives neither an issuer nor an instrument (the issuer is then the label's).
-- Flags (listed, never block, never change a value):
--   N4_issuer_page_label     page issuer and label issuer agree (the status of int_text_name_read). N5_instrument_page_label: the same
--                            for the instrument text. Their failures are the rows of int_text_name_held; not re-implemented here.
--                            Not applicable where one source has no value (page_only, label_only).
--   N6_debt_instrument_facts an instrument text that holds a debt word (seed name_word) has a principal, a rate or a spread on the row.
--   N7_equity_instrument_no_spread  an instrument text that holds an equity word and no debt word has no spread on the row.
--       Facts on the row are the TAGGED facts: int_field_normalised (principal_amount, principal_amount_usd, interest_rate,
--       interest_rate_cash, pik_rate, spread; status normalised, value not null) and the read rate terms of int_text_rate_read (all_in_rate,
--       cash_rate, pik_rate; spread, spread_cash, pik_spread). The fields the slice R constraints use. Never production.
--       A tagged or read ZERO counts as present (a spread of 0 fails N7; a principal of 0 passes N6 on a row with a fair value above zero).
--       Final fix wave (ruling 29a, macro name_n6_result): a row whose facts are ALL zero and whose fair value is not above zero FAILS N6,
--       listed with the possibly unfunded rows (consistent with an unfunded commitment line, not proven): the 407 such rows of one fund,
--       passes before, are failures now (scripts/text/q_lf_n6_zero.sql). No N7 failure is decided by a zero (q_l7f_zero_facts.sql).
--       COVERAGE (controller ruling 27): N6 and N7 read the instrument TEXT only. Where a fund has no instrument column the kind is printed as a
--       heading, and the text is empty or short, so the constraint evaluates few rows there; "no failure" for such a fund is not a clean result.
--       Widening to headings is slice C (class and lien), not done here.
--       fair_value_not_positive: the row's fair value fact is at or below zero. CONSISTENT WITH an unfunded commitment line; not proven (a
--       written-down loan has the same fair value). q_l7f_funded_sibling.sql counts the rows that have a funded sibling line.
--   N8_carried_issuer_label  a position that took its issuer from one printed cell above (issuer_origin carried) has a label issuer that
--                            equals the carried issuer. It is the N4 comparison on the carried positions, so a failure is also a held
--                            row of N4 and is LISTED THERE (listed_in), not a second time; N8 has no finding of its own. The plan's
--                            independent form was "the carried issuer begins the label" (letters and digits only): measured beside this one in
--                            q_l7f_gap_causes_built_facts.sql.
--   N9_head_is_headings      where a fund's rule cuts the label head at headings: the label's heading parts equal the heading texts above
--                            the position (case and white space ignored); a label whose head could not be cut (unparsed head_not_cut,
--                            head_brand_not_found) fails; a label whose level 0 heading was cut off although the printed issuer cell is the
--                            heading and the label's issuer put together (the over-cuts of baseline_int_label_head_cut_over_cut) fails with
--                            reason over_cut. One row per label: no label is listed twice.
--   N10_issuer_text_clean    the published issuer text has a letter, no bracketed footnote number and no affiliation word (seed name_word),
--                            for both sources (the published value whichever source gave it).
-- Columns: kind (hard, flag); result (pass, fail, not_applicable); reason (the failing check); part (issuer, instrument_text, label,
-- heading_text); value (the text tested); value_source: page or label, whose rule gave the value; value_rule_id, other_rule_id (the
-- rules involved; value_rule_id is the rule that gave the value in the slot named by value_source); rule_ids (both, non-null);
-- listed_in (N8 failure: the constraint whose held row already lists it); fair_value_not_positive (N6, N7); detail.
-- Agreement with the page or the label, and a word list, are consistency and a proxy, not correctness. No page was read by a person.
with pos as (
    select c.accession, c.context_id, c.cik, c.report_date, c.issuer_origin, c.instrument_origin, c.issuer_text, c.heading_text_0, c.heading_text_1
        , c.rule_id as page_rule_id
        , o.rule_id as label_rule_id, o.covering_rule_id, o.outcome, o.unparsed_reason
    from {{ ref('int_page_name_cell') }} c
    left join {{ ref('int_label_outcome') }} o on o.accession = c.accession and o.context_id = c.context_id
)

, iss as (
    select * from {{ ref('int_text_name_read') }} where is_published and part = 'issuer'
)

, ins as (
    select * from {{ ref('int_text_name_read') }} where is_published and part = 'instrument_text'
)

, w as (
    select * from {{ ref('int_text_name_word') }}
)

, tag as (
    select n.accession, n.context_id
        , bool_or(n.field in ('principal_amount', 'principal_amount_usd') and n.status = 'normalised' and n.value is not null)
            as tag_principal
        , bool_or(n.field in ('interest_rate', 'interest_rate_cash', 'pik_rate') and n.status = 'normalised' and n.value is not null)
            as tag_rate
        , bool_or(n.field = 'spread' and n.status = 'normalised' and n.value is not null) as tag_spread
        , bool_or(n.field in ('principal_amount', 'principal_amount_usd', 'interest_rate', 'interest_rate_cash', 'pik_rate', 'spread')
                  and n.status = 'normalised' and n.value is not null and n.value <> 0) as tag_nonzero
        , max(n.value) filter (where n.field = 'fair_value' and n.status = 'normalised') as fair_value
    from {{ ref('int_field_normalised') }} n
    group by 1, 2
)

, facts as (
    select p.accession, p.context_id
        , coalesce(t.tag_principal, false) as has_principal
        , coalesce(t.tag_rate, false) or coalesce(coalesce(r.all_in_rate, r.cash_rate, r.pik_rate) is not null, false) as has_rate
        , coalesce(t.tag_spread, false) or coalesce(coalesce(r.spread, r.spread_cash, r.pik_spread) is not null, false) as has_spread
        -- final fix wave (ruling 29a): a principal, rate or spread fact that is not zero, tagged or read
        , coalesce(t.tag_nonzero, false)
          or coalesce(coalesce(r.all_in_rate, 0) <> 0 or coalesce(r.cash_rate, 0) <> 0 or coalesce(r.pik_rate, 0) <> 0
                      or coalesce(r.spread, 0) <> 0 or coalesce(r.spread_cash, 0) <> 0 or coalesce(r.pik_spread, 0) <> 0, false)
            as has_nonzero_fact
        , coalesce(t.fair_value <= 0, false) as fair_value_not_positive
    from pos p
    left join tag t on t.accession = p.accession and t.context_id = p.context_id
    left join {{ ref('int_text_rate_read') }} r on r.accession = p.accession and r.context_id = p.context_id
)

, carry as (
    select accession, context_id, string_agg(distinct problem, '; ' order by problem) as problems
    from ({{ page_name_carry_problems() }})
    group by 1, 2
)

, rebuild as (
    select accession, context_id, string_agg(distinct problem, '; ' order by problem) as problems
    from ({{ label_part_rebuild_all() }})
    group by 1, 2
)

, hpart as (
    select accession, context_id
        , max(text) filter (where level = 1) as label_h1
        , max(text) filter (where level = 0) as label_h0
    from {{ ref('int_label_part') }}
    where part = 'heading_text'
    group by 1, 2
)

, n1 as (
    select o.accession, o.context_id, o.cik, o.report_date, o.is_published
        , 'N1_label_rebuild' as constraint_name, 'hard' as kind
        , case when rb.accession is not null then 'fail' else 'pass' end as result
        , rb.problems as reason, 'label' as part, l.label as value
        , 'label' as value_source, o.rule_id as value_rule_id, null::varchar as other_rule_id
        , null::varchar as listed_in, null::boolean as fair_value_not_positive, null::varchar as detail
    from {{ ref('int_label_outcome') }} o
    join {{ ref('int_label') }} l on l.accession = o.accession and l.context_id = o.context_id
    left join rebuild rb on rb.accession = o.accession and rb.context_id = o.context_id
)

, n2 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N2_issuer_present' as constraint_name, 'hard' as kind
        , case when i.value is not null then 'pass' else 'fail' end as result
        , case when i.value is null then 'no issuer from the page or the label' end as reason
        , 'issuer' as part, i.value
        , 'page' as value_source, p.page_rule_id as value_rule_id, p.label_rule_id as other_rule_id
        , null::varchar as listed_in, null::boolean as fair_value_not_positive, null::varchar as detail
    from pos p
    left join iss i on i.accession = p.accession and i.context_id = p.context_id and i.value is not null
)

, n3 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N3_page_part_source' as constraint_name, 'hard' as kind
        , case when p.issuer_origin is null and p.instrument_origin is null then 'not_applicable' when cr.accession is not null then 'fail' else 'pass' end as result
        , cr.problems as reason
        , 'issuer' as part, p.issuer_text as value
        , 'page' as value_source, p.page_rule_id as value_rule_id, null::varchar as other_rule_id
        , null::varchar as listed_in, null::boolean as fair_value_not_positive
        , p.issuer_origin as detail
    from pos p
    left join carry cr on cr.accession = p.accession and cr.context_id = p.context_id
)

, n4 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N4_issuer_page_label' as constraint_name, 'flag' as kind
        , case i.status when 'agree' then 'pass' when 'differ' then 'fail' else 'not_applicable' end as result
        -- ruling 38: not applicable, and visible, where the label value is the whole-label fallback (listed as unparsed)
        , case when i.status = 'not_compared' then 'label_unparsed_listed' else i.difference_kind end as reason
        , 'issuer' as part, i.value
        , 'page' as value_source, p.page_rule_id as value_rule_id, p.label_rule_id as other_rule_id
        , null::varchar as listed_in, null::boolean as fair_value_not_positive, i.other_value as detail
    from pos p
    left join iss i on i.accession = p.accession and i.context_id = p.context_id
)

, n5 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N5_instrument_page_label' as constraint_name, 'flag' as kind
        , case i.status when 'agree' then 'pass' when 'differ' then 'fail' else 'not_applicable' end as result
        , case when i.status = 'not_compared' then 'label_unparsed_listed' else i.difference_kind end as reason
        , 'instrument_text' as part, i.value
        , 'page' as value_source, p.page_rule_id as value_rule_id, p.label_rule_id as other_rule_id
        , null::varchar as listed_in, null::boolean as fair_value_not_positive, i.other_value as detail
    from pos p
    left join ins i on i.accession = p.accession and i.context_id = p.context_id
)

, n6 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N6_debt_instrument_facts' as constraint_name, 'flag' as kind
        , {{ name_n6_result('x.has_debt_word', '(f.has_principal or f.has_rate or f.has_spread)', 'f.has_nonzero_fact',
                            'f.fair_value_not_positive') }} as result
        , {{ name_n6_reason('x.has_debt_word', '(f.has_principal or f.has_rate or f.has_spread)', 'f.has_nonzero_fact',
                            'f.fair_value_not_positive') }} as reason
        , 'instrument_text' as part, x.value
        , x.source as value_source, x.rule_id as value_rule_id, null::varchar as other_rule_id
        , null::varchar as listed_in, f.fair_value_not_positive
        , array_to_string(x.words_hit, ',') as detail
    from pos p
    join facts f on f.accession = p.accession and f.context_id = p.context_id
    left join w x on x.accession = p.accession and x.context_id = p.context_id and x.part = 'instrument_text'
)

, n7 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N7_equity_instrument_no_spread' as constraint_name, 'flag' as kind
        , case when not (coalesce(x.has_equity_word, false) and not coalesce(x.has_debt_word, false)) then 'not_applicable'
               when f.has_spread then 'fail' else 'pass' end as result
        , case when coalesce(x.has_equity_word, false) and not coalesce(x.has_debt_word, false) and f.has_spread
               then 'equity words only and a spread on the row' end as reason
        , 'instrument_text' as part, x.value
        , x.source as value_source, x.rule_id as value_rule_id, null::varchar as other_rule_id
        , null::varchar as listed_in, f.fair_value_not_positive
        , array_to_string(x.words_hit, ',') as detail
    from pos p
    join facts f on f.accession = p.accession and f.context_id = p.context_id
    left join w x on x.accession = p.accession and x.context_id = p.context_id and x.part = 'instrument_text'
)

, n8 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N8_carried_issuer_label' as constraint_name, 'flag' as kind
        , case when p.issuer_origin = 'carried' and i.status = 'agree' then 'pass'
               when p.issuer_origin = 'carried' and i.status = 'differ' then 'fail'
               else 'not_applicable' end as result
        , case when p.issuer_origin = 'carried' and i.status = 'differ' then i.difference_kind
               when p.issuer_origin = 'carried' and i.status = 'not_compared' then 'label_unparsed_listed' end as reason
        , 'issuer' as part, i.value
        , 'page' as value_source, p.page_rule_id as value_rule_id, p.label_rule_id as other_rule_id
        , case when p.issuer_origin = 'carried' and i.status = 'differ' then 'N4_issuer_page_label' end as listed_in
        , null::boolean as fair_value_not_positive, i.other_value as detail
    from pos p
    left join iss i on i.accession = p.accession and i.context_id = p.context_id
)

, n9 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N9_head_is_headings' as constraint_name, 'flag' as kind
        , case
            when p.outcome = 'unparsed' and p.unparsed_reason in ('head_not_cut', 'head_brand_not_found') then 'fail'
            when h.label_h1 is null then 'not_applicable'
            when h.label_h0 is not null
                 and lower(replace(p.issuer_text, ' ', '')) = lower(replace(h.label_h0 || coalesce(i.other_value, ''), ' ', ''))
                then 'fail'
            when lower(regexp_replace(trim(h.label_h1), '\s+', ' ', 'g')) is distinct from lower(regexp_replace(trim(p.heading_text_1), '\s+', ' ', 'g'))
                 or (h.label_h0 is not null and lower(regexp_replace(trim(h.label_h0), '\s+', ' ', 'g'))
                     is distinct from lower(regexp_replace(trim(p.heading_text_0), '\s+', ' ', 'g'))) then 'fail'
            else 'pass'
          end as result
        , case
            when p.outcome = 'unparsed' and p.unparsed_reason in ('head_not_cut', 'head_brand_not_found') then p.unparsed_reason
            when h.label_h1 is null then null
            when h.label_h0 is not null
                 and lower(replace(p.issuer_text, ' ', '')) = lower(replace(h.label_h0 || coalesce(i.other_value, ''), ' ', ''))
                then 'over_cut'
            when lower(regexp_replace(trim(h.label_h1), '\s+', ' ', 'g')) is distinct from lower(regexp_replace(trim(p.heading_text_1), '\s+', ' ', 'g'))
                 or (h.label_h0 is not null and lower(regexp_replace(trim(h.label_h0), '\s+', ' ', 'g'))
                     is distinct from lower(regexp_replace(trim(p.heading_text_0), '\s+', ' ', 'g'))) then 'heading_differs'
          end as reason
        , 'heading_text' as part, rd.core as value
        , 'label' as value_source
        , case when p.outcome = 'unparsed' then p.covering_rule_id else p.label_rule_id end as value_rule_id
        , null::varchar as other_rule_id
        , null::varchar as listed_in, null::boolean as fair_value_not_positive
        , 'label_h1=' || coalesce(h.label_h1, '') || ' label_h0=' || coalesce(h.label_h0, '') || ' page_h1=' || coalesce(p.heading_text_1, '')
          || ' page_h0=' || coalesce(p.heading_text_0, '') as detail
    from pos p
    left join hpart h on h.accession = p.accession and h.context_id = p.context_id
    left join {{ ref('int_label_read') }} rd on rd.accession = p.accession and rd.context_id = p.context_id
    left join iss i on i.accession = p.accession and i.context_id = p.context_id
)

, n10 as (
    select p.accession, p.context_id, p.cik, p.report_date, true as is_published
        , 'N10_issuer_text_clean' as constraint_name, 'flag' as kind
        , case when x.accession is null then 'not_applicable'
               when not x.has_letters or x.has_footnote_mark or x.has_affiliation_word then 'fail' else 'pass' end as result
        , nullif(concat_ws('+', case when not x.has_letters then 'no_letters' end
                           , case when x.has_footnote_mark then 'footnote_mark' end
                           , case when x.has_affiliation_word then 'affiliation_word' end), '') as reason
        , 'issuer' as part, x.value
        , x.source as value_source, x.rule_id as value_rule_id, null::varchar as other_rule_id
        , null::varchar as listed_in, null::boolean as fair_value_not_positive
        , array_to_string(x.words_hit, ',') as detail
    from pos p
    left join w x on x.accession = p.accession and x.context_id = p.context_id and x.part = 'issuer'
)

select
    u.*
    , list_filter([u.value_rule_id, u.other_rule_id], x -> x is not null) as rule_ids
from (
    select * from n1
    union all by name select * from n2
    union all by name select * from n3
    union all by name select * from n4
    union all by name select * from n5
    union all by name select * from n6
    union all by name select * from n7
    union all by name select * from n8
    union all by name select * from n9
    union all by name select * from n10
) u
