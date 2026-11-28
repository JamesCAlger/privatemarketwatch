-- Text slice L task L7: what the words of each published issuer and instrument text say. One row per (accession, context_id, part)
-- of int_text_name_read for the parts issuer and instrument_text of a published position (the published value, whichever source gave
-- it). A flag input of the name constraints N6, N7 and N10 (int_text_name_constraint): it decides nothing and changes no value.
--   has_debt_word, has_equity_word, has_affiliation_word
--                  the text holds a word of that list of the seed name_word, matched whole and with case ignored ("Preferred" inside an
--                  issuer is a word of the equity list: the constraints read the equity and debt flags of the INSTRUMENT part only, so an
--                  issuer such as "Preferred Apartment Communities" never makes a row equity). The seed's words are plain letters.
--   words_hit      the words found, as list:word, sorted
--   has_letters    the text holds a letter
--   has_footnote_mark  the text holds a bracketed number of one to three digits at any position (seed page_name_mark_pattern row
--                  footnote_digit_mark). A trailing mark was already removed from the published value, so what is found here is a
--                  bracket inside the text ("Fund (2) Holdings LLC"), which may be part of a name.
-- The word lists are ONE seed for every fund. The page cut's instrument_words (int_page_name_rule parameter cut) is another list with
-- another job (which text after a separator is an instrument, so where to cut a cell); the two are not merged.
-- Agreement of a word list with a reading is a proxy: a word says what kind of claim a text names, not what the claim is.
with published as (
    select accession, context_id, cik, report_date, part, value, source, rule_id
    from {{ ref('int_text_name_read') }}
    where is_published and part in ('issuer', 'instrument_text') and value is not null
)

, hit as (
    select p.accession, p.context_id, p.part, w.word_list, w.word
    from published p
    join {{ ref('name_word') }} w on regexp_matches(p.value, '(?i)\b' || w.word || '\b')
)

, agg as (
    select accession, context_id, part
        , bool_or(word_list = 'debt') as has_debt_word
        , bool_or(word_list = 'equity') as has_equity_word
        , bool_or(word_list = 'affiliation') as has_affiliation_word
        , list(distinct word_list || ':' || word order by word_list || ':' || word) as words_hit
    from hit
    group by 1, 2, 3
)

select
    p.accession, p.context_id, p.cik, p.report_date, p.part, p.value, p.source, p.rule_id
    , coalesce(a.has_debt_word, false) as has_debt_word
    , coalesce(a.has_equity_word, false) as has_equity_word
    , coalesce(a.has_affiliation_word, false) as has_affiliation_word
    , coalesce(a.words_hit, []::VARCHAR[]) as words_hit
    , regexp_matches(p.value, '\p{L}') as has_letters
    , regexp_matches(p.value, (select pattern from {{ ref('page_name_mark_pattern') }} where pattern_id = 'footnote_digit_mark'))
        as has_footnote_mark
from published p
left join agg a on a.accession = p.accession and a.context_id = p.context_id and a.part = p.part
