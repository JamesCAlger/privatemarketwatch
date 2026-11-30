-- C0 section 1: production's instrument type (fact_observation.instrument_type_as_read) against the printed instrument text, per fund: positions with a production type, split by whether the printed text names a revolver ('revolv') or a delayed draw ('delayed draw'). Shows production types that the printed text does not carry.
with p as (select cik, accession, context_id from int_row_corrected where is_published),
i as (select accession, context_id, lower(value) v from int_name_corrected where field = 'instrument_text' and is_published),
f as (select cik, accession_number a, src_context_id c, instrument_type_as_read typ, asset_category_as_read cat from fact_observation)
select p.cik, coalesce(f.typ, '(empty)') production_type, regexp_matches(coalesce(i.v, ''), 'revolv') text_names_revolver,
       regexp_matches(coalesce(i.v, ''), 'delayed draw') text_names_delayed_draw, i.v is not null as has_text, count(*) positions
from p join f on f.cik = p.cik and f.a = p.accession and f.c = p.context_id left join i using (accession, context_id)
where f.cat = 'LOAN'
group by all order by 1, 2, 3, 4, 5
