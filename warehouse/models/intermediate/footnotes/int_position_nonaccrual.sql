-- Whether each published position is on non-accrual, read from its footnotes (text slice F task F3, 2026-12-10). One row per
-- published position: (accession, context_id).
-- nonaccrual_status, a closed list:
--   nonaccrual  a footnote of the position gives status nonaccrual (int_position_status). Owner 2026-12-10: a footnote that
--               says part of the position is on non-accrual counts; no amount is carried. A position the filer only TAGS
--               to the non-accrual footnote, with no marker on its row, is not nonaccrual (owner 2026-12-11); it reads
--               accruing, and tag_only_nonaccrual is true so that it can be found.
--   accruing    an INFERENCE, not a statement of the filer: the position's row was read, every marker on it resolved to one
--               footnote, every footnote linked to it has a rule, and none of them says non-accrual. accruing_basis says
--               how strong the inference is:
--                 list_has_nonaccrual_note   the schedule's footnote list holds a non-accrual footnote (the fund uses one,
--                                            and this position does not carry it)
--                 list_has_none              no footnote of the list says non-accrual: either no position is on
--                                            non-accrual, or the fund discloses it another way in this filing
--   unknown     the footnotes of the position could not all be read; unknown_reason, the first that holds:
--                 no_printed_row         the position has no single printed row (int_footnote_position)
--                 no_footnote_list       no footnote list follows its table
--                 unresolved_marker      a marker on its row resolves to no footnote, or to several
--                 unclassified_footnote  a footnote linked to it has no rule
-- grade: for nonaccrual, int_position_status.grade. For accruing and unknown, null: an absence has no grade.
-- rule_id (slice 6 S2 follow-up, 2026-12-14, owner ruling: every value names the rule that gave it; a new column):
--   nonaccrual  the footnote rules that give the status (int_position_status.rule_ids), sorted, joined with ';'
--   accruing    the named global default of seed footnote_status_default (gd_nonaccrual_accruing): the inference above
--   unknown     null: no value was decided, so no rule gave one
with pos as (
    select p.accession, p.context_id, p.cik, p.report_date, p.placement_status, tl.list_seq
    from {{ ref('int_footnote_position') }} p
    left join {{ ref('int_footnote_table_list') }} tl on tl.accession = p.accession and tl.table_index = p.table_index
)

, status as (
    select accession, context_id, grade, routes, footnote_keys, rule_ids
    from {{ ref('int_position_status') }}
    where status_code = 'nonaccrual'
)

, bad_marker as (
    select distinct accession, context_id from {{ ref('int_footnote_mark') }} where footnotes <> 1
)

, unclassified as (
    select distinct l.accession, l.context_id
    from {{ ref('int_position_footnote') }} l
    join {{ ref('int_footnote_class') }} c on c.accession = l.accession and c.footnote_key = l.footnote_key
    where c.class_status = 'unclassified' and l.difference_cause is distinct from 'footnote_of_another_list'
)

, list_note as (
    select distinct f.accession, f.list_seq
    from {{ ref('int_footnote_class') }} c
    join {{ ref('int_footnote_printed') }} f on f.accession = c.accession and f.footnote_key = c.footnote_key
    where list_contains(c.statuses, 'nonaccrual')
)

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , case
        when s.context_id is not null then 'nonaccrual'
        when p.placement_status <> 'one_row' or p.list_seq is null or b.context_id is not null or u.context_id is not null
            then 'unknown'
        else 'accruing'
    end as nonaccrual_status
    , case
        when s.context_id is not null then null
        when p.placement_status <> 'one_row' then 'no_printed_row'
        when p.list_seq is null then 'no_footnote_list'
        when b.context_id is not null then 'unresolved_marker'
        when u.context_id is not null then 'unclassified_footnote'
    end as unknown_reason
    , case
        when s.context_id is not null or p.placement_status <> 'one_row' or p.list_seq is null
            or b.context_id is not null or u.context_id is not null then null
        when n.list_seq is not null then 'list_has_nonaccrual_note'
        else 'list_has_none'
    end as accruing_basis
    , s.grade
    , s.routes
    , s.footnote_keys
    , t.context_id is not null as tag_only_nonaccrual
    , case
        when s.context_id is not null then array_to_string(list_sort(s.rule_ids), ';')
        when p.placement_status <> 'one_row' or p.list_seq is null or b.context_id is not null or u.context_id is not null
            then null
        else (
            select min(d.rule_id) from {{ ref('footnote_status_default') }} d
            where d.status_code = 'nonaccrual' and d.value = 'accruing'
        )
    end as rule_id
from pos p
left join {{ ref('int_position_status_tag_only') }} t
    on t.accession = p.accession and t.context_id = p.context_id and t.status_code = 'nonaccrual'
left join status s on s.accession = p.accession and s.context_id = p.context_id
left join bad_marker b on b.accession = p.accession and b.context_id = p.context_id
left join unclassified u on u.accession = p.accession and u.context_id = p.context_id
left join list_note n on n.accession = p.accession and n.list_seq = p.list_seq
