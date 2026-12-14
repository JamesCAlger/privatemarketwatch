-- Slice 6 S6 (2026-12-14; plan S6): one finding per fund and report date whose concept set changed against the prior report date,
-- over int_concept_set_changed_detail. Columns: macro check_draft_finding (positions and fair value: every published position of the
-- fund on that date), plus:
--   prior_report_date   the date compared against
--   concepts_added, concepts_removed  the concepts, sorted, joined by ', ' (empty text where none)
-- In the ledger since owner checkpoint 2 (2026-12-15), kind disposable (a prompt to look, not an error).
-- seen: prior_report_date, concepts_added, concepts_removed. The finding is about one specific change, so a disposition holds for
-- exactly this change and reopens when the set of concepts added or removed changes (fund and date are in the id).
with f as (
    {{ check_draft_finding('concept_set_changed', ref('int_concept_set_changed_detail')) }}
)

, lists as (
    select cik, report_date, any_value(prior_report_date) as prior_report_date
        , coalesce(string_agg(concept_local, ', ' order by concept_local) filter (where change = 'added'), '') as concepts_added
        , coalesce(string_agg(concept_local, ', ' order by concept_local) filter (where change = 'removed'), '') as concepts_removed
    from {{ ref('int_concept_set_changed_detail') }}
    group by cik, report_date
)

select f.*, l.prior_report_date, l.concepts_added, l.concepts_removed
from f
join lists l on l.cik = f.cik and l.report_date = f.report_date
