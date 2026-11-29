-- L11 fix round 1 (ruling 39): label issuer parts that end in a comma, per fund, published or not, with the label core and the rule.
select right(l.cik,4) as cik, p.rule_id, count(*) as n, count(distinct r.core) as cores, min(p.text) as ex_issuer, min(r.core) as ex_core,
       min(l.label) as ex_label
from int_label_part p
join int_label l using (accession, context_id)
join int_label_read r using (accession, context_id)
where p.part = 'issuer' and rtrim(p.text) like '%,'
group by all order by 1
