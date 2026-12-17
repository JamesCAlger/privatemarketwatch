-- Task 4 step 3a: for every distinct (filing, company) of the two sides, the closest company of the other kind in the same filing.
--   marked_not_in_table: closest key in the filing's commitments table (int_commitment_company)
--   in_table_not_marked: closest key among the same filing's marked_not_in_table companies (marked, itself not in the table)
-- jw: jaro_winkler_similarity of the keys. tok: shared words divided by the word count of the shorter key.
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
, scored as (
    select *
        , jaro_winkler_similarity(company_key, other_key) as jw
        , len(list_intersect(string_split(company_key, ' '), string_split(other_key, ' ')))::double
          / least(len(string_split(company_key, ' ')), len(string_split(other_key, ' '))) as tok
    from pair
)
, best as (
    select cik, side, accession, report_date, company_key
        , arg_max(other_key, jw) as other_key, max(jw) as jw
        , arg_max(tok, jw) as tok
    from scored group by 1, 2, 3, 4, 5
)
select * from (
    select cik, side, report_date, accession, company_key, other_key, round(jw, 3) as jw, round(tok, 2) as tok from best
    union all
    -- companies with no candidate at all (filing has no companies of the other kind)
    select cik, side, report_date, accession, company_key, null, null, null from side_a where not exists (select 1 from pair p where p.side = side_a.side and p.accession = side_a.accession and p.company_key = side_a.company_key)
    union all
    select cik, side, report_date, accession, company_key, null, null, null from side_b where not exists (select 1 from pair p where p.side = side_b.side and p.accession = side_b.accession and p.company_key = side_b.company_key)
) order by side, cik, jw desc nulls last
