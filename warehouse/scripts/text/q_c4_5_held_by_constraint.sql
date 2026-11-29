-- C4: held rows and positions per constraint and fund (read side)
select constraint_name, cik, count(*) held_rows, count(distinct accession || '|' || context_id) positions
  , count(distinct accession || '|' || context_id) filter (where field = 'category') pos_category
  , count(distinct accession || '|' || context_id) filter (where field = 'lien') pos_lien
  , count(distinct accession || '|' || context_id) filter (where field = 'instrument_type') pos_type
  , count(distinct accession || '|' || context_id) filter (where field = 'issuer_kind') pos_issuer_kind
from int_text_class_held group by all order by 1, 2
