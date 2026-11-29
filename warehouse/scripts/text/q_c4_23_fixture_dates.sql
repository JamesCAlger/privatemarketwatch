-- C4: fixture positions with headings or cells: accession, report date, heading rows (run on a fixture ci.duckdb)
select p.cik, p.accession, p.context_id, p.report_date, h.heading_level, h.heading_rank, h.text
from int_text_class_position p left join int_position_heading h on h.accession = p.accession and h.context_id = p.context_id
where p.cik = '0000000003' or h.text is not null order by 1, 2, 3, h.heading_rank
