-- Slice I task I5b: real pairs for the legal-form test cases. (a) published issuers (int_industry_company_gics) that differ in
-- spelling and share one key that hits the cache (the normalisation joins them); (b) cache keys that still end in a legal form
-- production's pattern cannot remove (l.l.c., s.a., n.v., p.l.c.: a word ending in a full stop) while the same name without it
-- is also a cache key (the normalisation keeps them apart). Read only.
select 'a_joined' as part, company_name_key as k, string_agg(distinct issuer, ' | ') as names, any_value(company_gics_sub_industry) as sub
from main.int_industry_company_gics where company_status = 'hit'
group by company_name_key having count(distinct issuer) > 1 and count(distinct lower(issuer)) > 1
union all
select 'b_apart', c1.company_name_norm, c2.company_name_norm, c1.gics_sub_industry || ' / ' || c2.gics_sub_industry
from main.stg_company_gics c1
join main.stg_company_gics c2
  on c2.company_name_norm = regexp_replace(c1.company_name_norm, ',?\s*(l\.l\.c|s\.a|n\.v|p\.l\.c)$', '')
where regexp_matches(c1.company_name_norm, '(l\.l\.c|s\.a|n\.v|p\.l\.c)$')
order by 1 desc, 2
limit 60
