# Class corrections tested against the class read (task C10): the two lists

Files: `c10_reproduced_class_corrections.csv` (225 rows: 223 reproduced, 2 withdrawals of an empty type already absent) and
`c10_applied_class_corrections.csv` (1 applied; 6 corrections on positions that are not published, outcome `no_op`, reason `target_not_published`).
Account: `baseline_text_class_2026-11-29.md`, section C10 and its fix round 1.

What a row means
- Production applies its own corrections. C0 measured that on every row where production holds the field, production's value already equals the
  correction's value. So "reproduced" means: this layer's read, rolled up to production's schema, gives the value production's correction gives.
  It is agreement with a correction production already applies, a consistency. It is not evidence the correction is right, and the read can be wrong
  in the same way. Nothing is retired or deleted: production still applies every one of them.
- `class_basis` says what the read's value rested on: `page` (a printed text), `label_only` (the label fallback), `unsure_rule` (a vocabulary line
  on the unsure list), `default` (the page states no issuer kind and the value follows from the default company). A row with basis `default` is
  reproduced BY THE DEFAULT, not by a reading: 49 rows (31 issuer category, 18 exposure type).
- `rolled_up_value` is the read's value in production's schema; `read_category`, `read_lien`, `read_instrument_type`, `read_issuer_kind` are the
  read's own finer fields, beside it.
- `no_op target_not_published` is not a fault of the correction: the position is a joint venture's own schedule row; the class is read for
  published positions only.
- The one applied correction: the read follows the label fallback for the type, the correction (and its quoted evidence) says the printed line has
  no sub-type. The owner decides whether the label fallback may supply a type the page does not state.
- No page was read by a person.
