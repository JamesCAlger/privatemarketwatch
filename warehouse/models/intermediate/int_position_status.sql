-- The statuses a published position gets from its footnotes (text slice F task F3, 2026-12-10; layer 3 of the plan). One row
-- per (accession, context_id, status_code). Every status of seed footnote_status that a rule names comes out of this one
-- model: adding a status adds rows here and changes no model (task F6).
--
-- A position gets a status when a footnote linked to it (int_position_footnote) is classified with that status
-- (int_footnote_class), and
--   - the footnote's scope is marked_positions (int_footnote_scope): its number is printed on position rows. A footnote
--     printed for the whole schedule or a section is NOT applied here (its exceptions are in its text; later tasks);
--   - the position's row prints the footnote's number. A link found by the filer's tag ALONE gives no status (owner ruling
--     2026-12-11): such a footnote is marked on other rows, and where the tag and the page differed the page was right in
--     every row read (two loans of one fund, 872 m and 458 m, tagged non-accrual with no marker; the fund's own count of
--     non-accrual loans excludes them). The link stays in int_position_footnote with its cause, and
--     int_position_status_tag_only lists what was left out;
--   - a marker carried from the issuer's row gives a status only where the rule says the footnote is about the issuer
--     (int_footnote_rule.about issuer), or the filer's tag also links the position.
-- routes: both or marker_only: the strongest route among the footnotes that give the status.
-- link_grade: checked where one of those links was found by both routes, else untested.
-- rule_grade: owner where one of the rules was ruled by the owner, else untested (a draft nobody read).
-- grade: the weaker of the two: checked only where link_grade is checked and rule_grade is owner; else untested.
-- A filer who marks or tags the wrong position is read faithfully. All clear is not all correct.
with link as (
    select accession, context_id, footnote_key, cik, report_date, by_marker, by_tag, routes, marker_place, difference_cause
    from {{ ref('int_position_footnote') }}
    where difference_cause is distinct from 'footnote_of_another_list'
)

, class as (
    select accession, footnote_key, statuses, about, grade as rule_grade, rule_id
    from {{ ref('int_footnote_class') }}
    where class_status = 'classified' and scope = 'marked_positions'
)

, applied as (
    select
        l.accession, l.context_id, l.cik, l.report_date, u.status_code, l.footnote_key, l.routes, c.rule_grade, c.rule_id
        , c.about
    from link l
    join class c on c.accession = l.accession and c.footnote_key = l.footnote_key
    , unnest(c.statuses) as u (status_code)
    where l.by_marker and (l.by_tag or l.marker_place is distinct from 'issuer_row' or c.about = 'issuer')
)

select
    accession
    , context_id
    , status_code
    , cik
    , report_date
    , case when bool_or(routes = 'both') then 'both' when bool_or(routes = 'marker_only') then 'marker_only' else 'tag_only' end
        as routes
    , case when bool_or(routes = 'both') then 'checked' else 'untested' end as link_grade
    , case when bool_or(rule_grade = 'owner') then 'owner' else 'untested' end as rule_grade
    , case when bool_or(routes = 'both') and bool_or(rule_grade = 'owner') then 'checked' else 'untested' end as grade
    , list(distinct footnote_key order by footnote_key) as footnote_keys
    , list(distinct rule_id order by rule_id) as rule_ids
    , bool_or(about = 'issuer') as about_issuer
from applied
group by 1, 2, 3, 4, 5
