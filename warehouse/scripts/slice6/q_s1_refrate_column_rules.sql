-- Slice 6 S1: the read_printed_column rules for reference_rate (how a printed column is selected today).
select rule_id, cik, valid_from, valid_to, target, action, parameter, origin, rule_class, priority, left(evidence, 120) as evidence
from main.stg_reading_rule where action = 'read_printed_column' order by cik, valid_from
