-- C3 working list: every distinct heading key above a published position (key = int_page_heading.norm_text form, macro page_heading_key, recomputed here on int_position_heading.text), per fund: levels seen, positions (a position once per key), first and last quarter, one verbatim spelling, and whether the printed text (lower case) holds a class screen word as a whole word. Only keys that hold a screen word or an affiliation/jv/cash word are listed (industry and brand headings without one are not class headings).
with p as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
h as (select accession, context_id, heading_level, text,
        regexp_replace(regexp_replace(regexp_replace(lower(coalesce(text, '')), '\(?\s*continued\s*\)?', '', 'g'), '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g') k
      from int_position_heading),
j as (select p.cik, p.report_date, p.accession, p.context_id, h.heading_level, h.text, h.k from p join h using (accession, context_id))
select cik, k, min(text) text_printed, string_agg(distinct heading_level::varchar, '/') levels, count(distinct accession || context_id) positions,
       min(report_date) fq, max(report_date) lq,
       regexp_matches(lower(min(text)), '\b(debt|loans?|liens?|secured|unsecured|subordinated|equity|preferred|common|warrants?|structured|funds?|joint ventures?|notes?|bonds?|stocks?|cash|clo)\b') screen
from j group by cik, k
having screen or regexp_matches(k, 'controlled|affiliated|jointventure|cash|investments')
order by cik, positions desc
