-- Text slice L task L1: int_label has one row per (accession, context_id). Ceiling 0: the key is the grain every
-- later label model joins on; a duplicate would double a position's label parts. (A context with two marker rules
-- valid on one date would repeat here.)
select accession, context_id, count(*) as n
from {{ ref('int_label') }}
group by 1, 2
having count(*) > 1
