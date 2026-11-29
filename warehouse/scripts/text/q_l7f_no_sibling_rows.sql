-- Text slice L task L7 fix round 1, item 2: the marked N6 failures (fair value not above zero) with NO principal, rate or spread tagged or read in another
-- context of the same printed issuer in the same filing. Listed for a person: a possible written-down loan, or a commitment line with no funded line.
-- Read-only; first 200 rows by fund and issuer. Same definitions as q_l7f_funded_sibling.sql.
with marked as (
    select c.accession, c.context_id, c.cik, c.report_date, c.value as instrument
    from int_text_name_constraint c
    where c.constraint_name = 'N6_debt_instrument_facts' and c.result = 'fail' and c.fair_value_not_positive
)
, facts as (
    select t.accession, t.context_id
        , bool_or(t.field in ('principal_amount', 'principal_amount_usd', 'interest_rate', 'interest_rate_cash', 'pik_rate', 'spread')
                  and t.status = 'normalised' and t.value is not null) as any_tag
        , max(t.value) filter (where t.field = 'fair_value' and t.status = 'normalised') as fair_value
    from int_field_normalised t group by 1, 2
)
, rd as (
    select accession, context_id, coalesce(all_in_rate, cash_rate, pik_rate, spread, spread_cash, pik_spread) is not null as any_read
    from int_text_rate_read
)
, has_fact as (
    select p.accession, p.context_id, p.issuer_text, coalesce(f.any_tag, false) or coalesce(r.any_read, false) as has_fact, f.fair_value
    from int_page_name_cell p
    left join facts f on f.accession = p.accession and f.context_id = p.context_id
    left join rd r on r.accession = p.accession and r.context_id = p.context_id
)
select right(m.cik, 4) as fund, m.report_date, m.accession, m.context_id, me.issuer_text, m.instrument, me.fair_value
from marked m
join has_fact me on me.accession = m.accession and me.context_id = m.context_id
where not exists (select 1 from has_fact s where s.accession = me.accession and s.issuer_text = me.issuer_text and s.context_id <> me.context_id and s.has_fact)
order by 1, 5, 3, 4 limit 200;
