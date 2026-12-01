-- Task T2: how members are written on rule 10 aggregates (prefixes per axis), to choose the member text. Read-only.
select s.cik, regexp_replace(m.axis, ':.*$', '') as axis_prefix, regexp_replace(m.axis, '^.*:', '') as axis_local
    , regexp_replace(m.member, ':.*$', '') as member_prefix, m.member_kind
    , count(*) as members, count(distinct s.accession) as filings, any_value(m.member) as example
from int_source_row s
join stg_filed_context_member m on m.accession = s.accession and m.context_id = s.context_id
where s.role_rule = 10
group by all
order by 1, 3, 4
