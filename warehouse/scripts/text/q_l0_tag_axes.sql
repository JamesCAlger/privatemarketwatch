-- Text slice L measurement 6, 2026-11-26: axes other than the identifier axis on the contexts of published positions,
-- per fund: how many positions carry each axis, and sample members (non-ASCII replaced by '?'). Read-only.
with p as (
    select pp.cik, pp.accession, pp.context_id from int_page_position pp where pp.is_published
)
select p.cik, m.axis, m.member_kind, count(distinct p.accession || p.context_id) as positions, count(distinct m.member) as members
    , case when m.axis not like '%InvestmentIdentifierAxis' then
        left(regexp_replace(string_agg(distinct left(m.member, 50), ' ; '), '[^\x20-\x7E]', '?', 'g'), 300) end as some_members
from p join stg_filed_context_member m using (accession, context_id)
group by 1, 2, 3 order by 1, 4 desc
