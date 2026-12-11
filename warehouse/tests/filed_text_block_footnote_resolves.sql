-- Every footnote id a text block names is a footnote of the same filing. Returns the offenders.
with named as (
    select b.accession, b.block_index, u.footnote_id
    from {{ ref('stg_filed_text_block') }} b, unnest(b.footnote_ids) as u (footnote_id)
)

select named.accession, named.block_index, named.footnote_id
from named
left join {{ ref('stg_filed_footnote') }} n on n.accession = named.accession and n.footnote_id = named.footnote_id
where n.footnote_id is null
