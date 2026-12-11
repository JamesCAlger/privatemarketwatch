-- What each printed footnote says, by the rule of its wording family (text slice F tasks F2c and F2e, 2026-12-10). One row
-- per footnote that needs a rule: (accession, footnote_key).
-- A footnote needs a rule when it reaches a published position by either route (int_position_footnote) or its number is
-- printed for the whole schedule or a section (int_footnote_scope), and it is not the explanation of a column or a total.
-- The rule: the fund's footnote_status rule (int_footnote_rule) of the footnote's family_key in force at the filing's
-- report date.
-- class_status, a closed list:
--   classified    a rule is in force and names at least one status
--   no_status     a rule is in force and says the family gives no status
--   unclassified  no rule is in force: a wording not seen before, or one the two drafting runs disagreed on and the owner has
--                 not ruled. Counted under tests/int_footnote_unclassified_fund_ceiling.sql; never guessed.
-- statuses, about, grade: the rule's. Applying a status to positions is task F3; nothing is applied here.
with linked as (
    select distinct accession, footnote_key from {{ ref('int_position_footnote') }}
)

, needs as (
    select f.accession, f.footnote_key, f.cik, f.report_date, f.family_key, f.label, s.scope
    from {{ ref('int_footnote_printed') }} f
    join {{ ref('int_footnote_scope') }} s on s.accession = f.accession and s.footnote_key = f.footnote_key
    left join linked l on l.accession = f.accession and l.footnote_key = f.footnote_key
    where (l.footnote_key is not null or s.scope in ('whole_schedule', 'section')) and s.scope <> 'explanation'
)

select
    n.accession
    , n.footnote_key
    , n.cik
    , n.report_date
    , n.family_key
    , n.label
    , n.scope
    , r.rule_id
    , case when r.rule_id is null then 'unclassified' when len(r.statuses) = 0 then 'no_status' else 'classified' end
        as class_status
    , r.statuses
    , r.about
    , r.grade
from needs n
left join {{ ref('int_footnote_rule') }} r
    on r.cik = n.cik and r.family_key = n.family_key
    and n.report_date >= r.valid_from and (r.valid_to is null or n.report_date <= r.valid_to)
