-- Text slice L task L5: the label's value where it disagrees with the published page value, held beside the field and
-- not written into it. One row per (accession, context_id, part) of int_text_name_read with status differ.
--   constraint_name  N4_issuer_page_label (issuer), N5_instrument_page_label (instrument_text).
--   value            the label's value; page_value the published page value; rule_id the label's rule; page_rule_id the page's.
--   difference_kind  case_only, punctuation_only, label_longer, page_longer, different.
-- Every disagreement is held (none dropped, none excused); int_text_name_finding groups them.
-- Agreement is consistency, not correctness.
select
    accession
    , context_id
    , cik
    , report_date
    , part
    , case part when 'issuer' then 'N4_issuer_page_label' else 'N5_instrument_page_label' end as constraint_name
    , other_value as value
    , other_rule_id as rule_id
    , value as page_value
    , rule_id as page_rule_id
    , difference_kind
from {{ ref('int_text_name_read') }}
where status = 'differ'
