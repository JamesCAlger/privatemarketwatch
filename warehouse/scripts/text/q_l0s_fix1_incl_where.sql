-- Text slice L task L0 fix round 1, ruling 6: where "(incl. #% PIK)" sits in the printed cell. For every position with a
-- read cell whose text says incl/includes, by the printed shape: margin_read (the shape starts "<code>+" and a margin
-- role reads its number: spread_cash), margin_not_read (shape starts "<code>+", no margin role read it), all_in_rate
-- (the shape starts with a bare number or percent: the whole rate), other. Positions counted once per kind. Read-only.
with c as (
    select cik, accession, context_id, column_holds, shape, cell_text, field, status, pik_margin
    from int_text_rate_read_cell
    where regexp_matches(lower(cell_text), 'incl')
)
, pos as (
    select cik, accession, context_id
        , bool_or(regexp_matches(shape, '^[A-Za-z]+\+')) as code_plus_shape
        , bool_or(regexp_matches(shape, '^#')) as bare_number_shape
        , bool_or(field = 'spread_cash' and status = 'read') as margin_read
        , bool_or(pik_margin = 'included') as flagged_included
        , min(cell_text) as example
    from c group by all
)
select cik
    , case when code_plus_shape and margin_read then 'margin_read'
           when code_plus_shape then 'margin_not_read'
           when bare_number_shape then 'all_in_rate' else 'other' end as sits
    , count(*) as positions, count(*) filter (where flagged_included) as rule_flags_included, min(example) as example
from pos group by all order by 1, 2
