-- Text slice L task L7 fix round 1, item 2: the N6 failures whose fair value is not above zero ("marked" rows). Of them, how many have a principal,
-- rate or spread tagged or read in ANOTHER context of the same printed issuer in the same filing (a funded sibling line), and how many have none (a
-- possible written-down loan, or a commitment with no funded line). Same issuer = same page issuer text (int_page_name_cell.issuer_text), same accession.
-- Read-only. The rows with no funded sibling are listed by q_l7f_no_sibling_rows.sql.
with marked as (
    select c.accession, c.context_id, c.cik, c.report_date
    from int_text_name_constraint c
    where c.constraint_name = 'N6_debt_instrument_facts' and c.result = 'fail' and c.fair_value_not_positive
)
, facts as (
    select t.accession, t.context_id
        , bool_or(t.field in ('principal_amount', 'principal_amount_usd', 'interest_rate', 'interest_rate_cash', 'pik_rate', 'spread')
                  and t.status = 'normalised' and t.value is not null) as any_tag
    from int_field_normalised t group by 1, 2
)
, rd as (
    select accession, context_id, coalesce(all_in_rate, cash_rate, pik_rate, spread, spread_cash, pik_spread) is not null as any_read
    from int_text_rate_read
)
, has_fact as (
    select p.accession, p.context_id, p.issuer_text, coalesce(f.any_tag, false) or coalesce(r.any_read, false) as has_fact
    from int_page_name_cell p
    left join facts f on f.accession = p.accession and f.context_id = p.context_id
    left join rd r on r.accession = p.accession and r.context_id = p.context_id
)
, sib as (
    select m.accession, m.context_id, m.cik
        , exists (select 1 from has_fact me join has_fact s
                      on s.accession = me.accession and s.issuer_text = me.issuer_text and s.context_id <> me.context_id and s.has_fact
                  where me.accession = m.accession and me.context_id = m.context_id) as funded_sibling
    from marked m
)
select right(cik, 4) as fund, count(*) as marked_rows
    , count(*) filter (where funded_sibling) as with_funded_sibling
    , count(*) filter (where not funded_sibling) as no_funded_sibling
from sib group by 1 order by 1;
