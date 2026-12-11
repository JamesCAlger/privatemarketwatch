-- Text slice C task C3 (2026-11-29): heading texts above a published position that hold a class screen word and have no class_text
-- rule. One row per (cik, text_key). A listing only: the screen words (seed class_screen_word) are used for this list and never to
-- assign a value. A heading listed here is either a class heading the vocabulary has not mapped yet, or a heading that states no
-- class (an industry such as "Equity Real Estate Investment Trusts", a brand holding the word "Fund"), which then gets an explicit
-- states_no_class rule with a note so the list returns to its ceiling (test class_text_screen_fund_ceiling).
-- Match: the heading text in lower case with white space runs made one space (macro name_collapse), a screen word as a whole word
-- (\b on both sides). Key: macro class_text_key_heading. A rule counts when it is in force at the position's report date.
-- Population: positions published after corrections, all quarters. A heading with no screen word is never listed, whatever it says.
with pos as (
    select cik, accession, context_id, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, heading as (
    select p.cik, p.report_date, p.accession, p.context_id
        , {{ class_text_key_heading('h.text') }} as text_key
        , lower({{ name_collapse('h.text') }}) as text_lower
        , h.text
    from pos p
    join {{ ref('int_position_heading') }} h on h.accession = p.accession and h.context_id = p.context_id
)

, screened as (
    select hd.*, w.word
    from heading hd
    join {{ ref('class_screen_word') }} w on regexp_matches(hd.text_lower, '\b' || w.word || '\b')
)

, unruled as (
    select s.*
    from screened s
    where not exists (
        select 1 from {{ ref('int_class_text_rule') }} r
        where r.cik = s.cik and r.source = 'heading' and r.text_key = s.text_key
          and {{ class_text_rule_in_force('r', 's.report_date') }}
    )
)

select cik, text_key
    , min(text) as text_printed
    , count(distinct accession || '|' || context_id) as positions
    , min(report_date) as first_quarter
    , max(report_date) as last_quarter
    , string_agg(distinct word, ', ' order by word) as screen_words
from unruled
group by cik, text_key
