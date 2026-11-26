-- Text slice L measurement 6, 2026-11-26: tagged fields on published positions that bear on a split (instrument kind),
-- per fund, from int_context_feature; plus the facts whose value is text (not a number) on those contexts. Read-only.
with p as (
    select pp.cik, pp.accession, pp.context_id, cf.*
    from int_page_position pp join int_context_feature cf using (accession, context_id)
    where pp.is_published
)
select cik, count(*) as positions
    , count(*) filter (where has_principal) as principal
    , count(*) filter (where has_shares) as shares
    , count(*) filter (where has_principal and has_shares) as both_principal_shares
    , count(*) filter (where has_maturity) as maturity
    , count(*) filter (where has_rate) as rate
    , count(*) filter (where has_spread) as spread
    , count(*) filter (where has_pik_rate) as pik
    , count(*) filter (where has_term_fact) as any_term_fact
    , count(*) filter (where not has_term_fact and not has_shares and not has_principal) as nothing_but_value
from p group by 1 order by 1
