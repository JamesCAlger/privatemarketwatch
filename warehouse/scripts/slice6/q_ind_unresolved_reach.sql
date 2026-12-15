-- Slice 6 S5 industry rulings (2026-12-15): which unresolved-value reasons (int_unresolved_reason) and unresolved-value findings hold
-- an industry_filled or GICS value of a filled position. A status change on a filled row (ruling 4) or an emptied fill (ruling 3)
-- would move these. Read-only.
with filled as (
    select accession, context_id, industry_fill_source, not_industry_kind
    from main.int_industry_read
    where industry_fill_source in ('issuer_same_filing', 'issuer_other_filing')
)

select u.field, u.reason_id, f.industry_fill_source, coalesce(f.not_industry_kind, '-') as not_industry_kind
     , count(*) as values_n, count(distinct o.cik) as funds
from main.int_unresolved_reason u
join filled f on f.accession = u.accession and f.context_id = u.context_id
join main.int_observation_field o on o.accession = u.accession and o.context_id = u.context_id and o.field = u.field
where u.field in ('industry_text', 'industry_filled', 'gics_sector', 'gics_industry_group', 'gics_sub_industry')
group by all
order by 1, 2, 3, 4
