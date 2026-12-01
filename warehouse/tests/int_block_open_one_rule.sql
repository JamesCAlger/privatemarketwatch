-- Totals slice T5: at most one layout rule of the fund, in force at the report date, opens a block (an unlabelled_open
-- rule naming the total's innermost kind, or a label_heading or affiliation_in_class rule naming its label key). The
-- loader refuses two such rules in force at once; this checks the loaded rows. Error, ceiling 0.
select b.accession, b.row_index, count(*) as rules
from {{ ref('int_block_open') }} b
join {{ ref('int_block_layout_rule') }} r
    on r.cik = b.cik
    and (r.valid_from is null or b.report_date >= r.valid_from)
    and (r.valid_to is null or b.report_date <= r.valid_to)
    and ((r.layout = 'unlabelled_open' and b.label_kind = 'none' and list_contains(r.kinds, b.innermost_kind))
         or (r.layout in ('label_heading', 'affiliation_in_class') and b.label_key <> ''
             and list_contains(r.label_keys, b.label_key)))
group by 1, 2
having count(*) > 1
