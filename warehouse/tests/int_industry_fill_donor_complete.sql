-- Slice 6 S5, owner ruling 2026-12-14 (fill traceability): every filled position (int_industry_read industry_fill_source
-- issuer_same_filing or issuer_other_filing) has at least one donor row in int_industry_fill_donor, every donor row carries the filled
-- value (donor_industry_text equals industry_filled), every filled position names its source filing (fill_from_accession), and no
-- position that is not filled has a donor row, and no donor is listed twice for one position. Returns one row per problem. Error.
with filled as (
    select accession, context_id, fill_from_accession
    from {{ ref('int_industry_read') }}
    where industry_fill_source in ('issuer_same_filing', 'issuer_other_filing')
)

, donor as (
    select * from {{ ref('int_industry_fill_donor') }}
)

select 'filled position with no donor' as problem, f.accession, f.context_id, null::varchar as donor_context_id
from filled f
anti join donor d on d.accession = f.accession and d.context_id = f.context_id
union all
select 'filled position names no source filing', accession, context_id, null
from filled
where fill_from_accession is null
union all
select 'donor does not carry the filled value', accession, context_id, donor_context_id
from donor
where donor_industry_text is distinct from industry_filled
union all
select 'donor row of a position that is not filled', d.accession, d.context_id, d.donor_context_id
from donor d
anti join filled f on f.accession = d.accession and f.context_id = d.context_id
union all
select 'donor listed twice', accession, context_id, donor_context_id
from donor
group by accession, context_id, donor_accession, donor_context_id
having count(*) > 1
