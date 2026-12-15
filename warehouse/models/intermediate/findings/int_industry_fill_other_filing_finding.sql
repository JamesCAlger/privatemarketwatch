-- Slice 6 S5 (2026-12-15), owner ruling 2026-12-14: one finding per fund over int_industry_fill_other_filing_detail (positions under a
-- non-industry heading that borrow the issuer's industry from another filing). Columns: macro check_draft_finding (finding_id
-- md5('industry_fill_other_filing' | cik | group_id)), plus:
--   rows_md5   hash of the recipients, donor filings and borrowed values, sorted with JSON escaping
-- In the ledger (macro ledger_finding_sources). seen: group_id, group_version, rows_md5. The finding is about specific positions, so a
-- disposition reopens when a position joins or leaves the list (as int_status_tag_only_finding). Kind: seed check_group
-- (disposable_citation: the page is cited to show the issuer's industry in the filing the value came from).
with f as (
    {{ check_draft_finding('industry_fill_other_filing', ref('int_industry_fill_other_filing_detail')) }}
)

, rows_list as (
    select cik, group_id
        , md5(to_json(list(distinct evidence order by evidence))) as rows_md5
    from (
        select cik, group_id, to_json([accession, context_id, fill_from_accession, industry_filled]) as evidence
        from {{ ref('int_industry_fill_other_filing_detail') }}
    ) detail
    group by all
)

select f.*, r.rows_md5
from f
join rows_list r on r.cik = f.cik and r.group_id = f.group_id
