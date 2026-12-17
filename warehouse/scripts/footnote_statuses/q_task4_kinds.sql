-- Task 4 step 3b: sort every distinct (filing, company) of the two sides by how close its nearest candidate in q_task4_match.sql is.
--   same_name_other_spelling  equal after dropping legal words (inc, llc, ltd, limited, s a r l, units, the ...) and spaces, or jw >= 0.97
--   one_name_inside_other     one name (legal words dropped) is the start of the other, at a word boundary
--   close_jw_90_97            jw from 0.90 to under 0.97, not matched by the two rules above (read by eye in the report)
--   no_similar_name           anything else, or no candidate in the filing
with side_a as (
    select distinct cik, accession, company_key, report_date, 'marked_not_in_table' as side
    from int_commitment_table_detail where group_id = 'marked_not_in_table'
)
, side_b as (
    select distinct cik, accession, company_key, report_date, 'in_table_not_marked' as side
    from int_commitment_table_detail where group_id = 'in_table_not_marked'
)
, pair as (
    select a.cik, a.side, a.accession, a.report_date, a.company_key, t.company_key as other_key
    from side_a a join (select accession, company_key from int_commitment_company) t on t.accession = a.accession
    union all
    select b.cik, b.side, b.accession, b.report_date, b.company_key, m.company_key as other_key
    from side_b b join side_a m on m.accession = b.accession
)
, normed as (
    select *, jaro_winkler_similarity(company_key, other_key) as jw
        , trim(regexp_replace(regexp_replace(' ' || company_key || ' ', ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')
            , ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')) as n1
        , trim(regexp_replace(regexp_replace(' ' || other_key || ' ', ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')
            , ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')) as n2
    from pair
)
, flagged as (
    select *
        , (n1 = n2 or replace(n1, ' ', '') = replace(n2, ' ', '') or jw >= 0.97) as same_spelling
        , (starts_with(n1 || ' ', n2 || ' ') or starts_with(n2 || ' ', n1 || ' ')) and n1 <> '' and n2 <> '' as inside
    from normed
)
, best as (
    select cik, side, accession, report_date, company_key
        , arg_max(other_key, (case when same_spelling then 3 when inside then 2 else 0 end) + jw) as other_key
        , max(same_spelling) as same_spelling, max(inside) as inside, max(jw) as jw
    from flagged group by 1, 2, 3, 4, 5
)
, every as (
    select cik, side, accession, report_date, company_key from side_a
    union all select cik, side, accession, report_date, company_key from side_b
)
, kinds as (
    select e.cik, e.side, e.accession, e.report_date, e.company_key, b.other_key, b.jw
        , case when b.company_key is null then 'no_similar_name'
               when b.same_spelling then 'same_name_other_spelling'
               when b.inside then 'one_name_inside_other'
               when b.jw >= 0.90 then 'close_jw_90_97'
               else 'no_similar_name' end as kind
    from every e left join best b using (cik, side, accession, report_date, company_key)
)
select cik, side, kind, count(*) as company_filings, count(distinct company_key) as companies, count(distinct accession) as filings
from kinds group by 1, 2, 3 order by 2, 1, 3;
-- the matched ones, all of them
with side_a as (
    select distinct cik, accession, company_key, report_date, 'marked_not_in_table' as side
    from int_commitment_table_detail where group_id = 'marked_not_in_table'
)
, side_b as (
    select distinct cik, accession, company_key, report_date, 'in_table_not_marked' as side
    from int_commitment_table_detail where group_id = 'in_table_not_marked'
)
, pair as (
    select a.cik, a.side, a.accession, a.report_date, a.company_key, t.company_key as other_key
    from side_a a join (select accession, company_key from int_commitment_company) t on t.accession = a.accession
    union all
    select b.cik, b.side, b.accession, b.report_date, b.company_key, m.company_key as other_key
    from side_b b join side_a m on m.accession = b.accession
)
, normed as (
    select *, jaro_winkler_similarity(company_key, other_key) as jw
        , trim(regexp_replace(regexp_replace(' ' || company_key || ' ', ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')
            , ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')) as n1
        , trim(regexp_replace(regexp_replace(' ' || other_key || ' ', ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')
            , ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g')) as n2
    from pair
)
select cik, side, company_key, other_key, round(jw, 3) as jw
    , case when n1 = n2 or replace(n1, ' ', '') = replace(n2, ' ', '') or jw >= 0.97 then 'same_name_other_spelling'
           when (starts_with(n1 || ' ', n2 || ' ') or starts_with(n2 || ' ', n1 || ' ')) and n1 <> '' and n2 <> '' then 'one_name_inside_other'
           when jw >= 0.90 then 'close_jw_90_97' end as kind
    , count(distinct accession) as filings
from normed
where n1 = n2 or replace(n1, ' ', '') = replace(n2, ' ', '') or jw >= 0.90
    or ((starts_with(n1 || ' ', n2 || ' ') or starts_with(n2 || ' ', n1 || ' ')) and n1 <> '' and n2 <> '')
group by all order by kind, side, cik, company_key
