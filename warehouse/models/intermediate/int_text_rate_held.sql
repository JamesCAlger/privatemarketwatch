-- Plan item K3 (owner 2026-11-26; slice R phase 3 fix round 1): a reading a hard constraint blocks is kept as a HELD
-- value beside the field, marked with the constraint, not written into the shared field and not dropped. One row per
-- (accession, context_id, field, rule_id): each read cell value of a field that int_text_rate_read did not apply
-- because of constraints 1 to 4.
--   field spread_cash, pik_spread  constraint A1_spread_needs_reference_rate (no code printed on the position)
--   field pik_spread          also where the PIK number is a pik_rate cell whose rule says pik_margin (the PIK margin is
--                             derived from it): the held value is that PIK number, the cell is the pik_rate cell
--   field spread_cash, pik_spread  constraint A4_cash_margin_not_negative (task L0 fix round 2, rulings 6 and 9): the
--                             printed margin includes the PIK part ("incl") but is below it, so the PIK part is not a
--                             margin on that row. spread_cash: value = the printed margin, pik_part = the PIK part;
--                             pik_spread: value = the PIK part (the cash margin and the PIK margin are both not stored)
--   field floor               constraint A2_floor_needs_reference_rate
--   field fixed_rate          constraint A3_fixed_with_floating_terms (a fixed reading beside a reference rate, a
--                             printed code, a spread or a floor)
-- value: the printed value as the rule read it; rule_id, source_grade: the rule; cell_text: the printed text; pik_part:
-- for A4 rows, the PIK number printed beside the margin (null for the others).
with blocked as (
    select accession, context_id, cik, report_date, is_published, 'spread_cash' as field
        , 'A1_spread_needs_reference_rate' as constraint_name
    from {{ ref('int_text_rate_read') }} where spread_cash_status = 'constraint_spread_needs_reference_rate'
    union all
    select accession, context_id, cik, report_date, is_published, 'pik_spread', 'A1_spread_needs_reference_rate'
    from {{ ref('int_text_rate_read') }} where pik_spread_status = 'constraint_spread_needs_reference_rate'
    union all
    select accession, context_id, cik, report_date, is_published, 'spread_cash', 'A4_cash_margin_not_negative'
    from {{ ref('int_text_rate_read') }} where spread_cash_status = 'constraint_cash_margin_negative'
    union all
    select accession, context_id, cik, report_date, is_published, 'pik_spread', 'A4_cash_margin_not_negative'
    from {{ ref('int_text_rate_read') }} where pik_spread_status = 'constraint_pik_part_not_margin'
    union all
    select accession, context_id, cik, report_date, is_published, 'floor', 'A2_floor_needs_reference_rate'
    from {{ ref('int_text_rate_read') }} where floor_status = 'constraint_floor_needs_reference_rate'
    union all
    select accession, context_id, cik, report_date, is_published, 'fixed_rate', 'A3_fixed_with_floating_terms'
    from {{ ref('int_text_rate_read') }} where all_in_rate_status = 'constraint_fixed_with_floating_terms'
)

, pik_part as (
    select accession, context_id, min(value) as pik_part
    from {{ ref('int_text_rate_read_cell') }}
    where field = 'pik_rate' and status = 'read' and pik_margin is not null
    group by 1, 2
)

select
    b.accession
    , b.context_id
    , b.cik
    , b.report_date
    , b.is_published
    , b.field
    , b.constraint_name
    , c.rule_id
    , min(c.value) as value
    , any_value(c.source_grade) as source_grade
    , min(c.cell_text) as cell_text
    , case when b.constraint_name = 'A4_cash_margin_not_negative' then any_value(p.pik_part) end as pik_part
from blocked b
join {{ ref('int_text_rate_read_cell') }} c
    on c.accession = b.accession and c.context_id = b.context_id and c.status = 'read'
        and (c.field = b.field or (b.field = 'pik_spread' and c.field = 'pik_rate' and c.pik_margin is not null))
left join pik_part p on p.accession = b.accession and p.context_id = b.context_id
group by b.accession, b.context_id, b.cik, b.report_date, b.is_published, b.field, b.constraint_name, c.rule_id
