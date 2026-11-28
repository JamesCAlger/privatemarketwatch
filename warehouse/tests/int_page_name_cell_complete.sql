-- Text slice L task L4: int_page_name_cell has one row per published position, and every row says what it has or why not.
-- Ceiling 0 for every problem listed (hard constraint N2 is assessed in L5/L7; here: no position without an issuer or a
-- reason, and no value without its rule and grade):
--   keyed twice            two rows for one (accession, context_id) (two rules in force for one table signature and date)
--   position missing       a published position of int_page_position has no row
--   row without position   a row for a context that is not a published position
--   no issuer, no reason   issuer_text null and issuer_reason null
--   issuer and reason      issuer_text and issuer_reason both set
--   value without rule     issuer_text or instrument_text set and rule_id or grade null
--   issuer without origin  issuer_text set and issuer_origin or issuer_row null, or the reverse
--   issuer has no letter   an issuer text with no letter in it
--   mark left in           a footnote mark (seed page_name_mark_pattern) left in the issuer or instrument text
--   cut does not rebuild   a cut row whose issuer, separator and instrument do not give the printed cell (the label core)
--   instrument not cut     instrument_origin cut where instrument_cut is not cut, or the reverse
select accession, context_id, 'keyed twice' as problem
from {{ ref('int_page_name_cell') }} group by 1, 2 having count(*) > 1
union all
select pp.accession, pp.context_id, 'position missing'
from {{ ref('int_page_position') }} pp
anti join {{ ref('int_page_name_cell') }} n on n.accession = pp.accession and n.context_id = pp.context_id
where pp.is_published
union all
select n.accession, n.context_id, 'row without position'
from {{ ref('int_page_name_cell') }} n
anti join {{ ref('int_page_position') }} pp
    on n.accession = pp.accession and n.context_id = pp.context_id and pp.is_published
union all
select accession, context_id, 'no issuer, no reason'
from {{ ref('int_page_name_cell') }} where issuer_text is null and issuer_reason is null
union all
select accession, context_id, 'issuer and reason'
from {{ ref('int_page_name_cell') }} where issuer_text is not null and issuer_reason is not null
union all
select accession, context_id, 'value without rule'
from {{ ref('int_page_name_cell') }}
where (issuer_text is not null or instrument_text is not null) and (rule_id is null or grade is null)
union all
select accession, context_id, 'issuer without origin'
from {{ ref('int_page_name_cell') }}
where (issuer_text is not null) <> (issuer_origin is not null) or (issuer_text is not null) <> (issuer_row is not null)
union all
select accession, context_id, 'issuer has no letter'
from {{ ref('int_page_name_cell') }} where issuer_text is not null and not regexp_matches(issuer_text, '[A-Za-z]')
union all
select n.accession, n.context_id, 'mark left in'
from {{ ref('int_page_name_cell') }} n
cross join {{ ref('page_name_mark_pattern') }} m
where m.pattern_id = 'footnote_digit_mark'
  and (regexp_matches(n.issuer_text, m.pattern) or regexp_matches(n.instrument_text, m.pattern))
union all
select n.accession, n.context_id, 'cut does not rebuild'
from {{ ref('int_page_name_cell') }} n
join {{ ref('int_page_name_rule') }} r on r.rule_id = n.rule_id
join {{ ref('int_label_read') }} l on l.accession = n.accession and l.context_id = n.context_id
where n.instrument_cut = 'cut'
  and regexp_replace(trim(l.core), '\s+', ' ', 'g') <> n.issuer_text || r.cut_separator || n.instrument_text
union all
select accession, context_id, 'instrument not cut'
from {{ ref('int_page_name_cell') }}
where (instrument_origin = 'cut') <> coalesce(instrument_cut = 'cut', false)
