-- C11 fix round 1 (diagnostic): the not_yet_explained instrument_type rows where this layer reads no type and production holds one. What
-- text does production hold for them (instrument description, identifier), and what printed text this layer read the category from?
select c.cik, c.value_production, c.category_text, lower(f.instrument_description) instr, lower(f.source_identifier) idf, count(*) n
from cmp_class c
join cmp_row_set s on s.accession = c.accession and s.context_id = c.context_id and s.basis = 'published' and s.side = 'both'
join fact_observation f on f.accession_number = c.accession and f.src_context_id = coalesce(s.production_context_id, c.context_id) and f.is_published
where c.cause = 'not_yet_explained' and c.field = 'instrument_type' and c.value_here is null
group by all
order by n desc
