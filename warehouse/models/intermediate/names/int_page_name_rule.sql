-- The label_source rules (text slice L task L4, 2026-11-27) as typed columns: the wrapper copies' `reading_rules`
-- entries with action label_source (written by scripts/text/label_source_rules_to_wrappers.py, loaded by the readings
-- loader as stg_reading_rule rows whose parameter is canonical JSON). One row per rule: rule_id.
--
-- A rule says, for one fund, one table signature (int_page_schedule.table_signature) and a span of report dates:
--   issuer_column      the leaf signature (int_page_column.header_signature) of the column that holds the issuer
--   instrument_column  the leaf signature of the column that holds the instrument text, or null
--   carry              nearest_issuer_row (an empty issuer cell takes the issuer of the nearest row above in the same
--                      schedule that has an issuer cell, if that row has tagged facts) or none
--   cut_separator, cut_occurrence, cut_words, cut_tail_is_name   null, or: the issuer cell may print "Issuer <separator> Instrument"; the cell is cut at the first or last occurrence of the separator only where
--                      the tail holds an instrument word (cut_words, a regular expression, case ignored) and does not match cut_tail_is_name
--                      (a legal-form ending or an unmatched closing bracket: a company name); from the cell alone, never the label (int_page_name_cell)
-- source_grade: checked, matches_few_rows, untested, owner (what the rule's choice of columns has been shown to be).
-- Agreement with the page, the label or production is consistency, not correctness. No page was read by a person.
select
    rule_id
    , cik
    , valid_from
    , valid_to
    , json_extract_string(parameter, '$.table_signature') as table_signature
    , json_extract_string(parameter, '$.issuer_column') as issuer_column
    , json_extract_string(parameter, '$.instrument_column') as instrument_column
    , json_extract_string(parameter, '$.carry') as carry
    , json_extract_string(parameter, '$.cut.separator') as cut_separator
    , json_extract_string(parameter, '$.cut.occurrence') as cut_occurrence
    , json_extract_string(parameter, '$.cut.instrument_words') as cut_words
    , json_extract_string(parameter, '$.cut.tail_is_name') as cut_tail_is_name
    , json_extract_string(parameter, '$.source_grade') as source_grade
    , evidence
from {{ ref('stg_reading_rule') }}
where action = 'label_source'
