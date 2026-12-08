-- Slice I final fix wave, small fix 1: fact_observation joins the wh_ columns on production's own context id (src_context_id);
-- cmp_row_set compares production with the warehouse through a giver-to-taker bridge (an adopted rate-only pair whose taker is a
-- position, where production keeps the giver's context id). Production rows of fact_observation with wh_position_matched false
-- whose cmp_row_set row (published basis, side both) puts them on a warehouse published position under a DIFFERENT context id:
-- the warehouse holds them, the fact does not show it.
select f.cik, f.report_date, f.accession_number, f.src_context_id as production_context_id, c.context_id as warehouse_context_id
from fact_observation f
join cmp_row_set c
  on c.accession = f.accession_number and c.production_context_id = f.src_context_id and c.basis = 'published' and c.side = 'both'
where not f.wh_position_matched and c.context_id <> f.src_context_id
order by 1, 2, 3, 4
