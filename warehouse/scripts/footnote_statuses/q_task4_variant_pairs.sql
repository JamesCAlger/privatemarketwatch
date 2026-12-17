-- Fix round 1, point 2: every distinct pair of names the variant of q_task4_variant_sides.sql joins (a marked position whose key is not in the
-- filing's table under the strict key and is under the variant), with the legal form at the end of each name. legal_forms: differs = both names
-- end in a legal form and the forms are not the same form (inc and incorporated, corp and corporation, ltd and limited, lp and l p, and
-- s a r l, s r l and sarl count as the same); one_has_none = only one name ends in a legal form; same_form; no_form = neither.
with pos as (
    select distinct o.accession, o.cik
        , nullif(trim(regexp_replace(regexp_replace(lower(o.issuer), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') as k
    from int_observation o where o.commitment_status is not null and o.accession in (select accession from int_commitment_company)
)
, p2 as (select *, replace(regexp_replace(regexp_replace(k, '^the ', ''), '( (inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas))+$', ''), ' ', '') as vk from pos)
, t as (select accession, company_key as k, replace(regexp_replace(regexp_replace(company_key, '^the ', ''), '( (inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas))+$', ''), ' ', '') as vk from int_commitment_company)
, pr as (
    select p2.cik, p2.k as position_key, t.k as table_key, count(distinct p2.accession) as filings
    from p2 join t on t.accession = p2.accession and t.vk = p2.vk and t.k <> p2.k
    where not exists (select 1 from t t2 where t2.accession = p2.accession and t2.k = p2.k)
    group by 1, 2, 3
)
, f as (
    select *
        , trim(nullif(regexp_extract(regexp_replace(position_key, '^the ', ''), '((?: (?:inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas))+)$', 1), '')) as pf
        , trim(nullif(regexp_extract(regexp_replace(table_key, '^the ', ''), '((?: (?:inc|incorporated|llc|ltd|limited|corp|corporation|lp|l p|plc|s a r l|s r l|sarl|sas))+)$', 1), '')) as tf
    from pr
)
select cik, position_key, table_key, filings, pf as position_form, tf as table_form
    , case when pf is null and tf is null then 'no_form'
           when pf is null or tf is null then 'one_has_none'
           when regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(pf, 'incorporated', 'inc'), 'corporation', 'corp'), 'limited', 'ltd'), 'l p', 'lp'), 's r l|sarl', 's a r l')
              = regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(tf, 'incorporated', 'inc'), 'corporation', 'corp'), 'limited', 'ltd'), 'l p', 'lp'), 's r l|sarl', 's a r l') then 'same_form'
           else 'differs' end as legal_forms
from f order by legal_forms desc, cik, position_key
