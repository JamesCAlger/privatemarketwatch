-- Text slice L task L4 (fix round 1): int_page_name_cell has one row per published position, and every row says what it has or why not.
-- Ceiling 0 for every problem listed (hard constraint N2 is assessed in L5/L7; here: no position without an issuer or a
-- reason, and no value without its rule and grade). TRUE BY CONSTRUCTION for the first six problems today (they hold because of
-- how the model is written); they guard a later edit, not the data.
--   keyed twice            two rows for one (accession, context_id) (two rules in force for one table signature and date)
--   position missing       a published position of int_page_position has no row
--   row without position   a row for a context that is not a published position
--   no issuer, no reason   issuer_text null and issuer_reason null
--   issuer and reason      issuer_text and issuer_reason both set
--   value without rule     issuer_text or instrument_text set and rule_id or grade null
--   issuer without origin  issuer_text set and issuer_origin or issuer_row null, or the reverse
-- Checks that read the data and can fail on it:
--   issuer has no letter   an issuer text with no letter in it
--   mark left in           a footnote mark (seed page_name_mark_pattern, row footnote_digit_mark_trailing) left at the end of the issuer
--                          or instrument text
--   cut does not rebuild   a cut row whose head, separator and tail, with every digit bracket removed and white space collapsed,
--                          do not give the printed cell read again from the cell table (int_page_cell_column) the same way
--   cut breaks its guards  a cut row with an empty part, a tail without an instrument word, or a tail that matches the rule's name pattern
--   instrument not cut     instrument_origin cut where instrument_cut is not cut, or the reverse
--   refusal without tail   a refused cut with no cell_instrument_tail or no reason, or a held tail/reason on a row that is not refused
--   held tail not the end  a held tail that is not the end of the whole cell (issuer_text): printed text is dropped or invented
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
where m.pattern_id = 'footnote_digit_mark_trailing'
  and (regexp_matches(n.issuer_text, m.pattern) or regexp_matches(n.instrument_text, m.pattern)
       or regexp_matches(n.cell_instrument_tail, m.pattern))
union all
select n.accession, n.context_id, 'cut does not rebuild'
from {{ ref('int_page_name_cell') }} n
join {{ ref('int_page_name_rule') }} r on r.rule_id = n.rule_id
cross join (select pattern from {{ ref('page_name_mark_pattern') }} where pattern_id = 'footnote_digit_mark') m
where n.instrument_cut = 'cut'
  -- a cut that moved a closing bracket back (L11 A1) puts it after the instrument again to rebuild the cell
  and regexp_replace(regexp_replace(
          case when n.bracket_moved then left(n.issuer_text, length(n.issuer_text) - 1) || r.cut_separator || n.instrument_text || ')'
               else n.issuer_text || r.cut_separator || n.instrument_text end, m.pattern, '', 'g'), '\s+', ' ', 'g')
      is distinct from (
          select trim(regexp_replace(regexp_replace(string_agg(cc.text, ' ' order by cc.col_start), m.pattern, '', 'g'), '\s+', ' ', 'g'))
          from {{ ref('int_page_cell_column') }} cc
          where cc.accession = n.accession and cc.row_index = n.row_index and cc.header_signature = r.issuer_column
            and cc.shape <> 'footnote_mark')
union all
select n.accession, n.context_id, 'cut breaks its guards'
from {{ ref('int_page_name_cell') }} n
join {{ ref('int_page_name_rule') }} r on r.rule_id = n.rule_id
where n.instrument_cut = 'cut'
  and (trim(n.issuer_text) = '' or trim(n.instrument_text) = ''
       or not regexp_matches(n.instrument_text, r.cut_words)
       or regexp_matches(n.instrument_text, r.cut_tail_is_name))
union all
select accession, context_id, 'bracket moved without a cut or without a closing bracket'
from {{ ref('int_page_name_cell') }}
where bracket_moved and (instrument_cut is distinct from 'cut' or not ends_with(issuer_text, ')'))
union all
select accession, context_id, 'instrument not cut'
from {{ ref('int_page_name_cell') }}
where (instrument_origin = 'cut') <> coalesce(instrument_cut = 'cut', false)
union all
select accession, context_id, 'refusal without tail'
from {{ ref('int_page_name_cell') }}
where (instrument_cut = 'refused') <> (cell_instrument_tail is not null)
   or (instrument_cut = 'refused') <> (cut_refusal is not null)
   or (instrument_cut = 'refused' and cell_has_separator is not true)
union all
select accession, context_id, 'held tail not the end of the cell'
from {{ ref('int_page_name_cell') }}
where cell_instrument_tail is not null and not ends_with(issuer_text, cell_instrument_tail)
