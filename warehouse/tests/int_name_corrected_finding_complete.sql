-- Text slice L final fix wave (2026-11-28, ruling 34): the corrected-basis checks are complete and their findings are keyed as stated.
-- Ceiling 0 for each problem:
--   page position not published after corrections  a position with a printed published row (int_page_name_cell) that is not published
--                                                  after corrections: the page basis must be inside the one published basis
--   position lacks a check                         a position published after corrections without exactly one row per check (2)
--   fail without reason                            a failed row with no reason
--   failure in no finding / finding id differs      each failed row is in the finding of its group, and the id recomputed from the group
--                                                  key (cik | constraint | page key | label key) equals the stored one
--   finding positions differ                       a finding's positions are not the count of its failed rows
--   listing differs from the whole-label failures  the units of int_name_corrected_listing hold exactly the whole_label_no_page_row failures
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

, failed as (
    select c.cik, c.constraint_name, c.accession, c.context_id
        , left(md5(c.cik || '|' || c.constraint_name || '|none|'
                   || coalesce(kc.rule_key, kv.rule_key, 'none')), 16) as expected_id
    from {{ ref('int_name_corrected_constraint') }} c
    left join label_key kc on kc.rule_id = c.covering_rule_id
    left join label_key kv on kv.rule_id = c.value_rule_id
    where c.result = 'fail'
)

select pc.accession, pc.context_id, 'page position not published after corrections' as problem
from {{ ref('int_page_name_cell') }} pc
anti join pub p on p.accession = pc.accession and p.context_id = pc.context_id
union all
select p.accession, p.context_id, 'position lacks a check'
from pub p
left join per_pos x on x.accession = p.accession and x.context_id = p.context_id
where coalesce(x.n_rows, 0) <> 2 or coalesce(x.n_checks, 0) <> 2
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
select null, cast(l.rows_in_unit as varchar) || ' against ' || cast(w.n as varchar), 'listing differs from the whole-label failures'
from (select coalesce(sum(rows_in_unit), 0) as rows_in_unit from {{ ref('int_name_corrected_listing') }}) l
cross join (select count(*) as n from {{ ref('int_name_corrected_constraint') }}
            where constraint_name = 'whole_label_no_page_row' and result = 'fail') w
where l.rows_in_unit <> w.n
