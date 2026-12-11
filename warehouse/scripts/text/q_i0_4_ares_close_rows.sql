-- Slice I task I0 (e): why nine Ares 2026-06-30 positions (rows 2105 to 2114, q_i0_17) have no heading: the heading and
-- total-row closes (int_page_heading, int_page_heading_close) of that filing between rows 2090 and 2115, with the
-- industry-axis member of the close's context (stg_filed_context_member). A close with close_level 0 between the heading
-- and the positions drops the heading (int_position_heading, totals slice T4).
with a as (select distinct accession from int_row_corrected where cik = '0001287750' and report_date = date '2026-06-30')
select 'close' as kind, c.row_index, c.printed_label as text, c.close_level as level, c.close_by, c.innermost_kind,
    (select any_value(m.member) from stg_filed_context_member m
     where m.accession = c.accession and m.context_id = c.context_id and m.axis like '%EquitySecuritiesByIndustryAxis') as industry_member
from int_page_heading_close c join a using (accession) where c.row_index between 2090 and 2115
union all
select 'heading', h.row_index, h.text, h.level, null, null, null
from int_page_heading h join a using (accession) where h.row_index between 2090 and 2115
order by 2, 1
