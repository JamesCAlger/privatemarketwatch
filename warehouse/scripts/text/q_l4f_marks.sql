-- Text slice L task L4 fix round 1 (item 4): footnote marks on the issuer and instrument cells of published positions' rows (the cells
-- int_page_name_cell reads), as the seed pattern finds them. Per fund: cells with a mark; marks; marks NOT at the end of the cell
-- (more text follows the last bracket group); marks that directly follow a word character (no space); cells whose whole text is
-- marks (after the shape filter: shape footnote_mark cells are dropped before; these are text cells that become empty). Read-only.
with rc as (
    select n.cik, n.accession, n.row_index, r.issuer_column, r.instrument_column
    from int_page_name_cell n join int_page_name_rule r on r.rule_id = n.rule_id
)
, c as (
    select rc.cik, cc.text from int_page_cell_column cc
    join rc on rc.accession = cc.accession and rc.row_index = cc.row_index
    where cc.shape <> 'footnote_mark' and cc.header_signature in (rc.issuer_column, rc.instrument_column)
)
, m as (select pattern from page_name_mark_pattern where pattern_id = 'footnote_digit_mark')
select right(cik, 4) as fund, count(*) as cells_with_mark
    , sum(len(regexp_extract_all(text, m.pattern))) as marks
    , count(*) filter (where not regexp_matches(text, '(?:\s*\(\s*\d{1,3}\s*\))+\s*$')) as cells_with_non_trailing
    , count(*) filter (where regexp_matches(text, '[A-Za-z0-9.,]\(\s*\d{1,3}\s*\)')) as cells_mark_after_word_no_space
    , count(*) filter (where trim(regexp_replace(text, m.pattern, '', 'g')) = '') as cells_only_marks
    , min(text) filter (where not regexp_matches(text, '(?:\s*\(\s*\d{1,3}\s*\))+\s*$')) as example_non_trailing
from c cross join m where regexp_matches(text, m.pattern) group by 1 order by 1
