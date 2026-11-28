-- Text slice L task L6 (2026-11-28; unparsed labels added in fix round 1), check (e): what the proposed rule would do to the labels of the same fund that
-- are NOT in its unit, inside the dates it would carry (valid_from to valid_to of int_text_name_proposal_rule). One row per usable proposal (run_id,
-- unit_key, run_order). Adding a label_split rule that covers a date changes how every label of the fund at that date is read:
--   ambiguous_cores / ambiguous_labels     labels a fund rule already reads (int_label_read.status fund) that the proposed pattern also fits: they
--                                          would match two rules and become unparsed (ambiguous).
--   new_no_fit_cores / new_no_fit_labels   labels read by the global default (no fund rule covers the date) that the proposed pattern does not fit:
--                                          the new rule would cover their date and they would become unparsed (no_fit).
--   unparsed_other_cores / _labels         labels that are unparsed today and that the pattern newly fits, EXCEPT the labels of the fund's proposable
--                                          units (this unit's and its siblings': ruling 26, the grouping is ours). What counts: labels unparsed for
--                                          reasons no proposal can fix (head labels of a rule that cuts at headings), unpublished unparsed labels, other kinds. The rule
--                                          changes how they are read too; the acceptance asks for 0, so a rule that reaches labels no one looked
--                                          at is not accepted by a check. LIMIT: two sibling units' rules that fit each other are not stopped here,
--                                          conflicts_with_accepted catches them; a rule that fits a sibling's labels but whose sibling has no passing
--                                          rule is not stopped by anything but the owner, who sees the sibling in the worklist.
-- Cores are distinct (fund, report date, core); labels are the contexts of those cores. The count is over every context of the fund, published or not.
with rule as (
    select run_id, unit_key, run_order, pattern, cik, valid_from, valid_to
    from {{ ref('int_text_name_proposal_rule') }}
    where usable
)

, core as (
    select cik, report_date, status, core, count(*) as labels
    from {{ ref('int_label_read') }}
    where status in ('fund', 'default', 'unparsed')
    group by 1, 2, 3, 4
)

, sibling_core as (
    -- the labels of every PROPOSABLE unit of the fund, this unit's and the others' (fix round 2, controller ruling 26): the unit grouping is ours, so a
    -- label of a sibling unit is not a label the fund reads today and a rule is not rejected for fitting one. A label of a unit that is not proposable
    -- (a head label of a rule that cuts at headings, say) is NOT in this set and still counts. Compared by fund and core text.
    select distinct m.cik, m.core
    from {{ ref('int_text_name_unit_member') }} m
    join {{ ref('int_text_name_unit_label') }} u on u.unit_key = m.unit_key and u.proposable
)

select
    r.run_id, r.unit_key, r.run_order
    , count(*) filter (where c.status = 'fund' and regexp_full_match(c.core, r.pattern)) as ambiguous_cores
    , coalesce(sum(c.labels) filter (where c.status = 'fund' and regexp_full_match(c.core, r.pattern)), 0) as ambiguous_labels
    , count(*) filter (where c.status = 'default' and not regexp_full_match(c.core, r.pattern)) as new_no_fit_cores
    , coalesce(sum(c.labels) filter (where c.status = 'default' and not regexp_full_match(c.core, r.pattern)), 0) as new_no_fit_labels
    , count(*) filter (where c.status = 'unparsed' and sc.core is null and regexp_full_match(c.core, r.pattern)) as unparsed_other_cores
    , coalesce(sum(c.labels) filter (where c.status = 'unparsed' and sc.core is null and regexp_full_match(c.core, r.pattern)), 0) as unparsed_other_labels
from rule r
left join core c on c.cik = r.cik and c.report_date between r.valid_from and r.valid_to
left join sibling_core sc on sc.cik = c.cik and sc.core = c.core
group by 1, 2, 3
