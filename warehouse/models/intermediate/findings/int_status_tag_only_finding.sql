-- Slice 6 S10 (2026-12-15; plan S10): one finding per fund and status over int_status_tag_only_detail. Columns: macro
-- check_draft_finding (finding_id md5('status_tag_only' | cik | status code)), plus:
--   rows_md5   md5 of the finding's positions (accession | context_id), sorted and joined by ','
-- In the ledger (macro ledger_finding_sources). seen: group_id, group_version, rows_md5. The finding is about specific positions (a
-- tag the page does not support), so a disposition reopens when a position joins or leaves the list: a ruling made on 8 non-accrual
-- rows does not cover a 9th nobody looked at. Kind: seed check_group (disposable_citation: the page is cited to show no marker).
with f as (
    {{ check_draft_finding('status_tag_only', ref('int_status_tag_only_detail')) }}
)

, rows_list as (
    select cik, group_id
        , md5(string_agg(distinct accession || '|' || context_id, ',' order by accession || '|' || context_id)) as rows_md5
    from {{ ref('int_status_tag_only_detail') }}
    group by all
)

select f.*, r.rows_md5
from f
join rows_list r on r.cik = f.cik and r.group_id = f.group_id
