-- C4: one rule by id, and every rule for its key
select rule_id, cik, source, text_key, text_printed, category, lien, instrument_type, issuer_kind, under_category, valid_from, valid_to
from int_class_text_rule where text_key in (select text_key from int_class_text_rule where rule_id in ('165fdb79cd6a0790', '55383d733ef8fb8c'))
