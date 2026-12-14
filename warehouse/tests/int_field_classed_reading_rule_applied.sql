-- Slice 6 S4a (2026-12-14): the reading rules in int_field_classed are exactly the rows of the spread reading models, apart from the
-- class rules. Error, ceiling 0. Fails on:
--   a reading_rule row of int_field_classed with no row in a reading model on its field, or whose value, rule or applied
--   flag is not the model's (decided printed total: its value and rule, applied; undecided: the corrected value, not applied; PIK-only
--   absent: no value, applied);
--   a row of either model that int_field_classed does not carry as a reading rule;
--   a position and field with both a class candidate (signed or not) and a reading rule row: the two kinds must not meet (none do on
--   2026-12-14); a class candidate would take precedence, which nobody has ruled on.
-- Slice 6 S6a (2026-12-14): the page-over-tag rule's decided rows (int_rate_page_over_tag decision page) are reading rows too, on
-- interest_rate (the page number) and interest_rate_cash (its cash leg), applied; its rows that do not decide are not carried at all.
-- Slice 6 (2026-12-15): the rows of int_rate_margin_reading_absent are reading rows too, on interest_rate and interest_rate_cash, no
-- value, applied.
with c as (select * from {{ ref('int_field_classed') }})
, reading as (
    select accession, context_id, 'spread' as field, reading_rule_id as rule, value, decision <> 'unresolved' as decides
    from {{ ref('int_spread_printed_total') }}
    union all
    select accession, context_id, 'spread', reading_rule_id, null::double, true
    from {{ ref('int_spread_pik_only_absent') }}
    union all
    select r.accession, r.context_id, x.field, r.reading_rule_id, x.value, true
    from {{ ref('int_rate_page_over_tag') }} r
    cross join lateral (values ('interest_rate', r.interest_rate), ('interest_rate_cash', r.interest_rate_cash)) x(field, value)
    where r.decision = 'page'
    union all
    select m.accession, m.context_id, x.field, m.reading_rule_id, null::double, true
    from {{ ref('int_rate_margin_reading_absent') }} m
    cross join (values ('interest_rate'), ('interest_rate_cash')) x(field)
)

select c.accession, c.context_id, c.field, 'reading_rule row with no reading model row' as problem
from c
anti join reading r on r.accession = c.accession and r.context_id = c.context_id and r.field = c.field
where c.rule_kind = 'reading_rule'
union all
select c.accession, c.context_id, c.field, 'reading_rule row differs from its model row'
from c
join reading r on r.accession = c.accession and r.context_id = c.context_id and r.field = c.field
where c.rule_kind = 'reading_rule'
  and (c.rule is distinct from r.rule or c.applied is distinct from r.decides
       or (r.decides and c.value is distinct from r.value) or (not r.decides and c.value is distinct from c.value_before))
union all
select r.accession, r.context_id, r.field, 'reading model row not carried as a reading rule'
from reading r
anti join (select * from c where rule_kind = 'reading_rule') c2
    on c2.accession = r.accession and c2.context_id = r.context_id and c2.field = r.field
union all
select r.accession, r.context_id, r.field, 'class candidate and reading rule on one position and field'
from reading r
semi join {{ ref('int_class_value_candidate') }} k on k.accession = r.accession and k.context_id = r.context_id and k.field = r.field
