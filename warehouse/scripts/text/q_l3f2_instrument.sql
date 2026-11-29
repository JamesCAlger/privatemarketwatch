-- Text slice L task L3 fix round 2: Apollo instrument_text differences by kind (all quarters), with how many of the page_only ones
-- are labels now unparsed (no instrument from the label), and two examples per kind. Counts only; no cause is fixed here. Read-only.
with h as (
    select h.*, o.outcome, o.unparsed_reason
    from int_text_name_held h join int_label_outcome o using (accession, context_id)
    where h.part = 'instrument_text' and h.cik = '0001837532'
)
select difference_kind, coalesce(unparsed_reason, outcome) as label_outcome, count(*) as n
    , any_value(substr(page_value, 1, 45)) as ex_page, any_value(substr(value, 1, 45)) as ex_label
from h group by 1, 2 order by n desc
