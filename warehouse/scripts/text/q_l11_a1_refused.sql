-- L11 A1: published positions whose page cut was refused, by fund and reason, and published positions with a moved bracket (if the column exists)
select cik, instrument_cut, cut_refusal, count(*) as positions, count(distinct issuer_text) as cells from int_page_name_cell group by 1, 2, 3 order by 1, 2, 3
