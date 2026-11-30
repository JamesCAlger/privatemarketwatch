-- T4 defect 1: printed total rows by how they close (int_page_heading_close), per fund; and the rows of
-- int_page_heading_total against int_page_total_row status aggregate (EXCEPT both ways on accession and row). Read-only.
-- Run from warehouse/.
select cik, close_by, coalesce(kind_level_from, '-') as kind_level_from, coalesce(innermost_kind, '-') as innermost_kind
    , count(*) as rows_
    , count(*) filter (where label_key <> '') as labelled
from int_page_heading_close
group by all
union all
select cik, 'heading_total_not_in_total_row', '-', '-', count(*), null
from (select cik, accession, row_index from int_page_heading_total
      except select cik, accession, row_index from int_page_total_row where status = 'aggregate')
group by all
union all
select cik, 'total_row_not_in_heading_total', '-', '-', count(*), null
from (select cik, accession, row_index from int_page_total_row where status = 'aggregate'
      except select cik, accession, row_index from int_page_heading_total)
group by all
order by 1, 2, 3, 4
