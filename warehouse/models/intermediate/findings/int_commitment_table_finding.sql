-- Footnote statuses slice (2026-12-17; spec section 3): one finding per fund, report date and group over int_commitment_table_detail.
-- Columns: macro check_draft_finding, plus rows_md5 (the finding's positions, sorted). seen: group_id, group_version, rows_md5: the
-- finding is about specific positions, so a disposition reopens when one joins or leaves.
with f as (
    {{ check_draft_finding('commitment_table', ref('int_commitment_table_detail')) }}
)

, rows_list as (
    select cik, report_date, group_id
        , md5(string_agg(distinct accession || '|' || context_id, ',' order by accession || '|' || context_id)) as rows_md5
    from {{ ref('int_commitment_table_detail') }}
    group by all
)

select f.*, r.rows_md5
from f
join rows_list r on r.cik = f.cik and r.report_date = f.report_date and r.group_id = f.group_id
