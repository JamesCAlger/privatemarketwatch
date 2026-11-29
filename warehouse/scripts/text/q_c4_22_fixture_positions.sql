-- C4: the CI fixture's published positions: entry point, cash flag, instrument text, headings and the class read (run on a fixture ci.duckdb)
select p.cik, p.context_id, p.read_by, p.is_cash, p.category, p.category_status, p.lien, p.instrument_type, p.issuer_kind
  , n.value as instrument_text, n.source as instr_src
  , (select string_agg(h.text, ' > ' order by h.heading_rank desc) from int_position_heading h where h.accession = p.accession and h.context_id = p.context_id) headings
from int_text_class_position p
left join int_text_name_read n on n.accession = p.accession and n.context_id = p.context_id and n.part = 'instrument_text'
order by 1, 2
