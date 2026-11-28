-- Text slice L task L5 fix round 1 (controller ruling 19, owner Q8): the label's instrument where it is NOT published, held beside the
-- field. A position whose page rule has no instrument column takes its instrument only from the separator text in the cell; where the cell
-- gives none, the field is empty and the label's instrument is held here, with the cell's held tail (int_page_name_cell.cell_instrument_tail,
-- the text after a separator whose cut was refused) where there is one. Driven by the rule row (int_page_name_rule.instrument_column is
-- null), never by a fund. One row per (accession, context_id).
--   value            the label's instrument (normalised); rule_id the label rule; page_rule_id the page rule that has no instrument column
--   cell_tail        the cell's held tail, or null
--   tail_equals_label  the cell tail equals the label's instrument (macro name_difference = agree)
-- Not a disagreement (the page has no value to differ from), so it is not in int_text_name_held and has no finding.
-- Agreement is consistency, not correctness.
with src as (
    {{ name_two_source() }}
)

select
    accession
    , context_id
    , cik
    , report_date
    , is_published
    , label_value as value
    , label_rule_id as rule_id
    , page_rule_id
    , cell_tail
    , cell_tail is not null and {{ name_difference('cell_tail', 'label_value') }} = 'agree' as tail_equals_label
from src
where part = 'instrument_text' and page_value is null and label_value is not null and page_rule_no_instrument
