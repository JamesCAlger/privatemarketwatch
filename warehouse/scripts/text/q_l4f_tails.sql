-- Text slice L task L4 fix round 1: the text after the LAST separator in the raw issuer cells of published positions of rules with a cut
-- (all cells holding the separator, before any rule): count of cells, whether it holds a list word, and whether it ends in a legal form
-- word (a company-name tail). Read-only.
with rc as (
    select n.cik, n.accession, n.row_index, r.issuer_column, r.cut_separator, r.cut_words
    from int_page_name_cell n join int_page_name_rule r on r.rule_id = n.rule_id where r.cut_separator is not null
)
, c as (
    select rc.cik, rc.cut_words, trim(regexp_replace(cc.text, '\s+', ' ', 'g')) as cell, rc.cut_separator as sep
    from int_page_cell_column cc join rc on rc.accession = cc.accession and rc.row_index = cc.row_index
    where cc.shape <> 'footnote_mark' and cc.header_signature = rc.issuer_column
)
, t as (
    select cik, cell, sep, cut_words, string_split(cell, sep) as p from c where contains(cell, sep)
)
select right(cik, 4) as fund
    , trim(regexp_replace(p[len(p)], '\(\s*\d{1,3}\s*\)', '', 'g')) as tail
    , regexp_matches(p[len(p)], cut_words) as has_word
    , regexp_matches(trim(regexp_replace(p[len(p)], '\(\s*\d{1,3}\s*\)', '', 'g')), '(?i)\b(?:inc|llc|ltd|limited|corp|corporation|company|co|plc|lp|l\.p|l\.l\.c|s\.a|gmbh|n\.v|b\.v|holdings?|partners)\.?$') as ends_legal
    , len(p) - 1 as n_sep, count(*) as cells
from t group by all order by has_word desc, ends_legal desc, cells desc
