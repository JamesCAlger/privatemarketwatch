-- Text slice C task C3: a class_text rule's key is its printed spelling put through the same macro the coverage uses
-- (class_text_key_instrument for an instrument text, class_text_key_heading for a heading). Ceiling 0, error: a key typed by hand
-- that the macro would not give could never match a position (and would show only as a dead rule).
with r as (
    select rule_id, cik, source, text_key, text_printed
        , case source when 'instrument_text' then {{ class_text_key_instrument('text_printed') }}
                      else {{ class_text_key_heading('text_printed') }} end as key_from_printed
    from {{ ref('int_class_text_rule') }}
)
select * from r where text_key is distinct from key_from_printed
