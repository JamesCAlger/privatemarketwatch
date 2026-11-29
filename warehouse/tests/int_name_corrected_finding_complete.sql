-- Text slice L final fix wave (2026-11-28, ruling 34): the corrected-basis checks are complete and their findings are keyed as stated.
-- Ceiling 0 for each problem:
--   page position not published after corrections  a position with a printed published row (int_page_name_cell) that is not published
--                                                  after corrections: the page basis must be inside the one published basis
--   position lacks a check                         a position published after corrections without exactly one row per check (4 since
--                                                  L11 part B: N2, the whole-label flag, N4 and N5 _corrected)
--   fail without reason                            a failed row with no reason
--   failure in no finding / finding id differs      each failed row is in the finding of its group, and the id recomputed from the group
--                                                  key (cik | constraint | page key | label key) equals the stored one. The page key is
--                                                  'none' where the row names no page rule, else the page rule's key; the label key is
--                                                  the key of other_rule_id, else covering_rule_id, else value_rule_id, else 'none'
--   finding positions differ                       a finding's positions are not the count of its failed rows
--   listing differs from its rows                  the units of int_name_corrected_listing hold exactly the issuer rows of
--                                                  int_name_corrected that are whole-label with no printed row, or unparsed labels on a
--                                                  row found after corrections (L11 part B)
--   whole-label failure not listed                 a whole_label_no_page_row failure whose position is not of those rows
--   unparsed label not listed / listing without check  (L11 fix round 1, ruling 38 and review M8) an N4 _corrected row not applicable with
--                                                  reason label_unparsed_listed whose position is not a listed row; and, from the other
--                                                  side, the rows of the listing kind label_unparsed_page_row_after_corrections are not as
--                                                  many as those N4 _corrected rows (an independent source: the constraint model)
with pub as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, per_pos as (
    select accession, context_id, count(*) as n_rows, count(distinct constraint_name) as n_checks
        , count(*) filter (where result = 'fail' and reason is null) as fails_without_reason
    from {{ ref('int_name_corrected_constraint') }}
    group by 1, 2
)

, label_key as (
    {{ name_label_rule_key() }}
)

, page_key as (
    {{ name_page_rule_key() }}
)

, failed as (
    select c.cik, c.constraint_name, c.accession, c.context_id
        , left(md5(c.cik || '|' || c.constraint_name || '|'
                   || case when c.page_rule_id is null then 'none' else coalesce(pk.rule_key, c.page_rule_id) end || '|'
                   || coalesce(ko.rule_key, kc.rule_key, kv.rule_key, 'none')), 16) as expected_id
    from {{ ref('int_name_corrected_constraint') }} c
    left join page_key pk on pk.rule_id = c.page_rule_id
    left join label_key ko on ko.rule_id = c.other_rule_id
    left join label_key kc on kc.rule_id = c.covering_rule_id
    left join label_key kv on kv.rule_id = c.value_rule_id
    where c.result = 'fail'
)

, listed_rows as (
    select accession, context_id
    from {{ ref('int_name_corrected') }}
    where field = 'issuer'
      and (reason = 'no_page_row_whole_label' or (page_row_found_by = 'after_corrections' and label_unparsed_reason is not null))
)

select pc.accession, pc.context_id, 'page position not published after corrections' as problem
from {{ ref('int_page_name_cell') }} pc
anti join pub p on p.accession = pc.accession and p.context_id = pc.context_id
union all
select p.accession, p.context_id, 'position lacks a check'
from pub p
left join per_pos x on x.accession = p.accession and x.context_id = p.context_id
where coalesce(x.n_rows, 0) <> 4 or coalesce(x.n_checks, 0) <> 4
union all
select accession, context_id, 'fail without reason' from per_pos where fails_without_reason > 0
union all
select f.accession, f.context_id, 'failure in no finding / finding id differs'
from failed f
anti join {{ ref('int_name_corrected_finding') }} g
    on g.finding_id = f.expected_id and g.cik = f.cik and g.constraint_name = f.constraint_name
union all
select null, g.finding_id, 'finding positions differ'
from {{ ref('int_name_corrected_finding') }} g
left join (select expected_id, count(distinct accession || '|' || context_id) as n from failed group by 1) f on f.expected_id = g.finding_id
where g.positions is distinct from f.n
union all
select null, cast(l.rows_in_unit as varchar) || ' against ' || cast(w.n as varchar), 'listing differs from its rows'
from (select coalesce(sum(rows_in_unit), 0) as rows_in_unit from {{ ref('int_name_corrected_listing') }}) l
cross join (select count(*) as n from listed_rows) w
where l.rows_in_unit <> w.n
union all
select c.accession, c.context_id, 'whole-label failure not listed'
from {{ ref('int_name_corrected_constraint') }} c
anti join listed_rows r on r.accession = c.accession and r.context_id = c.context_id
where c.constraint_name = 'whole_label_no_page_row' and c.result = 'fail'
union all
select c.accession, c.context_id, 'unparsed label not listed'
from {{ ref('int_name_corrected_constraint') }} c
anti join listed_rows r on r.accession = c.accession and r.context_id = c.context_id
where c.constraint_name = 'N4_issuer_page_label_corrected' and c.reason = 'label_unparsed_listed'
union all
select null, cast(l.n as varchar) || ' against ' || cast(c.n as varchar), 'listing without check'
from (select coalesce(sum(rows_in_unit), 0) as n from {{ ref('int_name_corrected_listing') }}
      where unit_kind = 'label_unparsed_page_row_after_corrections') l
cross join (select count(*) as n from {{ ref('int_name_corrected_constraint') }}
            where constraint_name = 'N4_issuer_page_label_corrected' and reason = 'label_unparsed_listed') c
where l.n <> c.n
