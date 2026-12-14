-- Slice 6 S6 (2026-12-14): production's FX02 and FX03 on the warehouse. Every published fair value and cost whose filed unit
-- (int_field_read.unit) is not US dollars (production's token test), per fund, field and unit, by what decided the final value:
-- decided (status class has_value or withdrawn: a rule such as reported_in_usd, or a correction) or not (the rows of
-- int_foreign_unit_detail). Read-only.
with u as (
    select r.accession, r.context_id, r.cik, r.field, r.unit, upper(trim(coalesce(r.unit, ''))) as tok
    from int_field_read r
    semi join (select accession, context_id from int_row_corrected where is_published) p using (accession, context_id)
    where r.field in ('fair_value', 'cost') and r.unit is not null
)
select u.cik, u.field, u.unit, o.status_class, o.status, o.reason, coalesce(o.rule_id, '-') as rule_id
     , coalesce(o.correction_id, '-') as correction_id
     , case when o.status_class in ('has_value', 'withdrawn') then 'decided' else 'not decided (finding)' end as decided
     , count(*) as values
from u
join int_observation_field o on o.accession = u.accession and o.context_id = u.context_id and o.field = u.field
where not (u.tok = '' or u.tok = 'USD' or regexp_matches(u.tok, '(^|[^A-Z])USD([^A-Z]|$)'))
group by all
order by 1, 2, 3, 4, 5
