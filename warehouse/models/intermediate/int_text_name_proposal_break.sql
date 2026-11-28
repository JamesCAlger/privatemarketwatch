-- Text slice L task L6 (2026-11-28; unparsed labels added in fix round 1), check (e): what the proposed rule would do to the labels of the same fund that
-- are NOT in its unit, inside the dates it would carry (valid_from to valid_to of int_text_name_proposal_rule). One row per usable proposal (run_id,
-- unit_key, run_order). Adding a label_split rule that covers a date changes how every label of the fund at that date is read:
--   ambiguous_cores / ambiguous_labels     labels a fund rule already reads (int_label_read.status fund) that the proposed pattern also fits: they
--                                          would match two rules and become unparsed (ambiguous).
--   new_no_fit_cores / new_no_fit_labels   labels read by the global default (no fund rule covers the date) that the proposed pattern does not fit:
--                                          the new rule would cover their date and they would become unparsed (no_fit).
--   unparsed_other_cores / _labels         labels that are unparsed today for another reason (any unparsed label that is not one of this unit's
--                                          cores: the other units of the worklist, unpublished labels) and that the pattern newly fits: the rule
--                                          changes how they are read too. Not harmful by itself, but the acceptance asks for 0 of everything, so
--                                          a rule that reaches labels no one looked at is not accepted by a check.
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

, unit_core as (
    select distinct unit_key, core from {{ ref('int_text_name_unit_member') }}
)

select
    r.run_id, r.unit_key, r.run_order
    , count(*) filter (where c.status = 'fund' and regexp_full_match(c.core, r.pattern)) as ambiguous_cores
    , coalesce(sum(c.labels) filter (where c.status = 'fund' and regexp_full_match(c.core, r.pattern)), 0) as ambiguous_labels
    , count(*) filter (where c.status = 'default' and not regexp_full_match(c.core, r.pattern)) as new_no_fit_cores
    , coalesce(sum(c.labels) filter (where c.status = 'default' and not regexp_full_match(c.core, r.pattern)), 0) as new_no_fit_labels
    , count(*) filter (where c.status = 'unparsed' and uc.core is null and regexp_full_match(c.core, r.pattern)) as unparsed_other_cores
    , coalesce(sum(c.labels) filter (where c.status = 'unparsed' and uc.core is null and regexp_full_match(c.core, r.pattern)), 0) as unparsed_other_labels
from rule r
left join core c on c.cik = r.cik and c.report_date between r.valid_from and r.valid_to
left join unit_core uc on uc.unit_key = r.unit_key and uc.core = c.core
group by 1, 2, 3
