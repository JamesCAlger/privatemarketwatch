-- Slice 6, before S7 (2026-12-15): the 315 contexts the role reader leaves unresolved (int_source_row, what the warning test
-- baseline_int_source_row_unresolved counts) against the 307 rows of int_unresolved_row_detail: per fund, the rows a correction
-- made a position (int_row_corrected; their role is decided, so they are not in the finding) and the rows in the finding. Read-only.
select s.cik, count(*) as unresolved_in_reader
    , count(r.accession) as made_position_by_correction
    , count(*) - count(r.accession) as in_finding_detail
    , (select count(*) from main.int_unresolved_row_detail d where d.cik = s.cik) as detail_rows
from main.int_source_row s
left join main.int_row_corrected r on r.accession = s.accession and r.context_id = s.context_id
where s.role = 'unresolved'
group by s.cik
union all
select '(all)', count(*), count(r.accession), count(*) - count(r.accession), (select count(*) from main.int_unresolved_row_detail)
from main.int_source_row s
left join main.int_row_corrected r on r.accession = s.accession and r.context_id = s.context_id
where s.role = 'unresolved'
order by 1
