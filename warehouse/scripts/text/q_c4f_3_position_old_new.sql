-- C4 fix round 1: the position model before (int_text_class_position, the table the first build left in the database) and after
-- (int_class_position): every position whose category, lien, type or issuer kind changed, grouped by the cause visible in the new row
select n.cik, n.read_by, n.category_status, o.category as old_cat, n.category as new_cat, o.lien as old_lien, n.lien as new_lien
  , o.instrument_type as old_type, n.instrument_type as new_type, o.issuer_kind as old_ik, n.issuer_kind as new_ik, count(*) n
from int_class_position n
join int_text_class_position o on o.accession = n.accession and o.context_id = n.context_id
where o.category is distinct from n.category or o.lien is distinct from n.lien or o.instrument_type is distinct from n.instrument_type
   or o.issuer_kind is distinct from n.issuer_kind
group by all order by n desc
