-- L9 fix round (ruling 31): every position where production cuts a cell that the page rule REFUSED to cut (cause
-- production_cuts_where_page_rule_refuses on the issuer row, the instrument row or both), one row per position (docs/l9_refused_cut.csv).
select i.cik, i.report_date, i.accession, i.context_id,
       i.value_new as printed_cell_issuer_text, i.cut_refusal, i.cell_instrument_tail as held_tail,
       i.value_production as production_issuer, n.value_production as production_instrument, n.value_new as warehouse_instrument,
       i.cause as issuer_cause, n.cause as instrument_cause
from cmp_name i join cmp_name n on n.accession = i.accession and n.context_id = i.context_id and n.field = 'instrument_text'
where i.field = 'issuer' and (i.cause = 'production_cuts_where_page_rule_refuses' or n.cause = 'production_cuts_where_page_rule_refuses')
order by i.cik, i.accession, i.context_id;
