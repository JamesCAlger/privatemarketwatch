-- Slice I measure 8: positions under a non-industry section at the industry level (Blue Owl commitments, HPS joint
-- ventures and structured finance). Do they have industry elsewhere? (a) same issuer under an industry heading in the
-- same filing; (b) same issuer under an industry heading in any filing of the fund; (c) production extracted_industry.
with pos as (select accession, context_id, cik from int_row_corrected where is_published)
, lvl as (
    select h.accession, h.context_id, p.cik, lower(trim(regexp_replace(h.text, '\s*\(continued\)\s*$', '', 'i'))) t
    from int_position_heading h join pos p using (accession, context_id)
    where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
)
, nonind as (
    select * from lvl
    where t like '%commitment%' or t like '%joint venture%' or t like 'structured finance%'
)
, iss as (
    select accession, context_id, lower(value) issuer from int_name_corrected where field = 'issuer' and is_published
)
, ind_by_issuer as (
    select l.cik, l.accession, i.issuer, min(l.t) ind
    from lvl l join iss i using (accession, context_id)
    where not (l.t like '%commitment%' or l.t like '%joint venture%' or l.t like 'structured finance%')
    group by all
)
, prod as (
    select accession_number accession, src_context_id context_id, extracted_industry ind from stg_holdings
)
select n.cik, n.t section, count(*) positions,
    count(*) filter (where exists (select 1 from ind_by_issuer b where b.cik = n.cik and b.accession = n.accession and b.issuer = i.issuer)) same_filing,
    count(*) filter (where exists (select 1 from ind_by_issuer b where b.cik = n.cik and b.issuer = i.issuer)) any_filing,
    count(pr.ind) prod_has_industry
from nonind n
left join iss i using (accession, context_id)
left join prod pr using (accession, context_id)
group by 1, 2 order by 1, 3 desc

