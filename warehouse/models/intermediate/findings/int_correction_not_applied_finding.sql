-- Slice 6 S5 (2026-12-15; plan S5 "corrections not applied", spec 2.4): one finding per fund, correction store, outcome and reason over
-- int_correction_not_applied_detail. Columns: macro check_draft_finding (finding_id md5('correction_not_applied' | cik | store |
-- outcome | reason); positions = distinct targets; fair value = the targeted published positions, each counted once), plus:
--   corrections         distinct corrections in the finding
--   correction_ids_md5  md5 of the finding's correction ids, sorted and joined by ','
-- In the ledger (macro ledger_finding_sources). seen: corrections, correction_ids_md5. Plan S5 asks for the corrections' ids in seen
-- so that a disposition reopens when the set changes; the md5 of the sorted list does exactly that and keeps seen short (one finding
-- holds 842 corrections). The ids themselves are in the detail. Kind: seed check_group (all fix_only).
with f as (
    {{ check_draft_finding('correction_not_applied', ref('int_correction_not_applied_detail')) }}
)

, ids as (
    select cik, store, group_id, reason
        , count(distinct correction_id) as corrections
        , md5(string_agg(distinct correction_id, ',' order by correction_id)) as correction_ids_md5
    from {{ ref('int_correction_not_applied_detail') }}
    group by all
)

select f.*, i.corrections, i.correction_ids_md5
from f
join ids i on i.cik = f.cik and i.store = f.store and i.group_id = f.group_id and i.reason is not distinct from f.reason
