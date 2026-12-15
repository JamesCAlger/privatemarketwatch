-- Slice 6 close (2026-12-15): where the nine no-heading positions of one filing sit on the page, with their neighbours.
-- Read-only.
select p.*
from main.int_page_position p
where p.accession = '0001628280-26-050307'
  and p.context_id in ('c-1843','c-1844','c-1845','c-1846','c-1847','c-1848','c-1849','c-1850','c-1851','c-1853','c-1854','c-1855','c-1856','c-1857','c-1858')
order by p.row_index
