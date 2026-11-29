-- C8 owner list docs/c8_class_constraint_failures.csv (written by scripts/text/l8_export_list.py): the failed rows of constraints K1 to K10
-- (int_text_class_constraint, read side, all quarters) grouped by fund, constraint, the printed text that gave the class (the category rule's
-- text and source) and what is on the row. Positions and quarters over all quarters; fair value in the fund's latest quarter (tagged,
-- normalised). One example with its quarter, issuer and key. Fix round 1: a plain reading and a question per constraint, built from counts a
-- query can show (fair value not above zero, principal equal to the share count, a rate on the row); no name is read. A failing row is a place
-- to look, never called an error.
with f as (
    select k.*, rt.source as rule_source, rt.text_printed
        , (select max(k2.report_date) from int_text_class_constraint k2 where k2.cik = k.cik and k2.constraint_name = 'K1') as fund_latest
    from int_text_class_constraint k
    left join int_class_text_rule rt on rt.rule_id = k.category_rule_id
    where k.result = 'fail'
)
, fv as (
    select accession, context_id, max(value) as fair_value from int_field_normalised where field = 'fair_value' and status = 'normalised' group by 1, 2
)
, pr as (
    select accession, context_id
        , max(value) filter (where field = 'principal_amount') as principal, max(value) filter (where field = 'shares') as shares
    from int_field_normalised where field in ('principal_amount', 'shares') and status = 'normalised' group by 1, 2
)
, g as (
    select d.fund_name as fund, f.cik, f.constraint_name as constraint_id, any_value(f.constraint_in_words) as constraint_in_words
        , f.category, coalesce(f.rule_source || ': ' || f.text_printed, f.category_source) as printed_text_that_gave_the_class
        , case when regexp_replace(regexp_replace(f.facts_present, '(^|[+])(no_lien|no_principal|principal_nonzero)', '', 'g'), '^[+]', '') = ''
               then 'no principal, rate or spread'
               else regexp_replace(regexp_replace(f.facts_present, '(^|[+])(no_lien|no_principal|principal_nonzero)', '', 'g'), '^[+]', '') end as on_the_row_raw
        , coalesce(f.reason, '') as reason
        , count(distinct f.accession || '|' || f.context_id) as positions, count(distinct f.report_date) as quarters
        , min(f.report_date) as first_quarter, max(f.report_date) as last_quarter
        , sum(v.fair_value) filter (where f.report_date = f.fund_latest) as fair_value_latest_quarter
        , count(distinct f.accession || '|' || f.context_id) filter (where f.fair_value_not_positive) as n_fair_value_not_above_zero
        , count(distinct f.accession || '|' || f.context_id) filter (where p.principal is not null and p.principal = p.shares) as n_principal_equals_shares
        , count(distinct f.accession || '|' || f.context_id) filter (where list_contains(string_split(f.facts_present, '+'), 'rate')) as n_with_rate
        , min(f.report_date::varchar || ' ' || coalesce(i.value, '') || ' (' || f.accession || '|' || f.context_id || ')') as example
    from f
    left join fv v on v.accession = f.accession and v.context_id = f.context_id
    left join pr p on p.accession = f.accession and p.context_id = f.context_id
    left join dim_fund d on d.cik = f.cik
    left join int_text_name_read i on i.accession = f.accession and i.context_id = f.context_id and i.part = 'issuer'
    group by d.fund_name, f.cik, f.constraint_name, f.category, f.rule_source, f.text_printed, f.category_source, f.facts_present, f.reason
)
select fund, cik, constraint_id, constraint_in_words, category, printed_text_that_gave_the_class
    , case when reason like 'no_terms_fair_value_not_positive%' then 'only zero ' || on_the_row_raw else on_the_row_raw end as on_the_row
    , reason, positions, quarters, first_quarter, last_quarter, fair_value_latest_quarter
    , case constraint_id
        when 'K1' then case when reason like 'no_terms_fair_value_not_positive%' then 'Only a zero principal, rate or spread, and a fair value not above zero: consistent with unfunded commitment lines, not proven.'
                when n_fair_value_not_above_zero = positions
                then 'No principal, rate or spread, and a fair value not above zero on every position: consistent with unfunded commitment lines, not proven.'
                else 'No principal, rate or spread; the fair value is not above zero on ' || n_fair_value_not_above_zero || ' of ' || positions || ' positions.' end
        when 'K2' then 'A spread or reference rate on an equity position (' || n_with_rate || ' of ' || positions || ' also carry a rate). It may be a real floating term or a fixed rate stored as a spread.'
        when 'K4' then 'A non-zero principal on an equity position: the principal equals the share count on ' || n_principal_equals_shares || ' of ' || positions
                || ' positions and a rate is on the row for ' || n_with_rate || '. The principal column may hold a share count, a dollar amount or the stated amount of a preferred position; this query cannot tell which.'
        when 'K5' then 'A share count and no principal on a debt position (' || n_with_rate || ' of ' || positions || ' carry a rate). Units of a vehicle, or a principal read as shares.'
        when 'K6' then 'A principal on a warrant; it equals the share count on ' || n_principal_equals_shares || ' of ' || positions || ' positions.'
        when 'K10' then 'A rate, a principal or a share count on a cash position. Expected for money-market fund positions (a yield or a balance); this list does not test that.'
      end as reading
    , case constraint_id
        when 'K1' then 'Is this an unfunded commitment line (nothing drawn)? The filing''s commitment note would say.'
        when 'K2' then 'Is the spread a floating-rate term of this equity position, or a fixed rate stored as a spread?'
        when 'K4' then 'Is the principal a share count, a dollar amount, or the stated amount of a preferred position? Which of the two columns is right for these positions?'
        when 'K5' then 'Is the share count a count of units of the loan, or a principal read as shares?'
        when 'K6' then 'Is the principal a share count of the warrant?'
        when 'K10' then 'Is this a money-market fund position, so that the rate is its yield and the principal its balance?'
      end as question
    , example
from g
order by constraint_id, positions desc, cik
