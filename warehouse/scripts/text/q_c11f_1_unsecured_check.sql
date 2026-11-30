-- C11 fix round 1, ruling 41 (diagnostic, not in the model): on the not_yet_explained lien rows where this layer holds First Lien and production
-- Unsecured, does the text production's lien keyword rule searches (issuer name, instrument description, identifier, as fact_observation holds
-- them) contain the word "unsecured"? Also counted: production's other unsecured keywords ("subordinat", "mezzanine",
-- pipeline/lien_classification.py:55-59) and where the word sits.
with r as (
    select c.cik, c.accession, c.context_id, lower(coalesce(f.issuer_name_as_filed, '')) nm, lower(coalesce(f.instrument_description, '')) ins,
        lower(coalesce(f.source_identifier, '')) idf
    from cmp_class c
    join cmp_row_set s on s.accession = c.accession and s.context_id = c.context_id and s.basis = 'published' and s.side = 'both'
    join fact_observation f on f.accession_number = c.accession and f.src_context_id = coalesce(s.production_context_id, c.context_id)
        and f.is_published
    where c.cause = 'not_yet_explained' and c.field = 'lien_position' and c.value_here = 'First Lien' and c.value_production = 'Unsecured'
)
select cik, count(*) rows_
    , count(*) filter (where contains(nm || ' ' || ins || ' ' || idf, 'unsecured')) has_unsecured
    , count(*) filter (where contains(nm, 'unsecured')) in_name
    , count(*) filter (where contains(ins, 'unsecured')) in_instrument
    , count(*) filter (where contains(idf, 'unsecured')) in_identifier
    , count(*) filter (where regexp_matches(nm || ' ' || ins || ' ' || idf, 'subordinat|mezzanine')) has_other_unsecured_keyword
    , count(*) filter (where not regexp_matches(nm || ' ' || ins || ' ' || idf, 'unsecured|subordinat|mezzanine')) no_keyword
    , count(*) filter (where contains(nm, 'mezzanine')) mezzanine_in_name
    , count(distinct nm) issuer_names
    , any_value(idf) example_identifier
from r
group by all
order by cik
