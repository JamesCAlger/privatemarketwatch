-- L11 fix round 1: the compiled test label_split_old_new_cut without its ceiling filter (every fund and reason with its count).
-- Text slice L task L2 fix rounds 1 and 2: the cut of each label_split rule against the cut of the pattern it was restated
-- from. The OLD cut is production's pattern in the wrapper copy (staging.hierarchy_extract, dispatch.issuer_name_strip_re and
-- the generic pipe and ' - ' splits, applied in production's order, as scripts/text/q_l0_wrapper_patterns.sql applied them to
-- the label) run on the label's CORE text; the NEW cut is int_label_part (issuer and instrument_text). Over EVERY context of a
-- fund that a fund rule reads, not only published positions. A label where the two cuts differ is given the reason whose
-- STATED CAUSE it meets; a difference that meets none is `unexplained`. Each (fund, reason) has a ceiling (var
-- label_split_old_new_max, keyed by cik then reason; no key is ceiling 0, so `unexplained` is 0 unless a measured count is
-- named in the var and listed by scripts/text/q_l2f2_unexplained.sql). The test fails if a count rises over its ceiling.
--   old_cut_inside_a_count            the old last-comma cut lands inside a count (a comma between two digits) that the new
--                                     pattern keeps whole in the instrument text
--   old_dash_cut_new_keeps_whole      the old cut was at ' - ', old has an instrument, new has none, and the rule in force
--                                     declares no ' - ' separator
--   new_instrument_phrase_old_lacked  old has no instrument and the new instrument text begins with a phrase the old strip did not
--                                     list: Unsecured facility, Senior convertible notes, Series X units, "Series X  Preferred" and
--                                     "LLC  Interest" with two spaces
--   old_dash_cut_new_guard_refuses_no_instrument_word  (ruling 22; split by cause in the final fix wave, ruling 23 D1) the old cut at the
--                                     first ' - ' gave an instrument, the rule's guard refuses the cut at the last ' - ' because the
--                                     tail holds no instrument word (the rule's cut.instrument_words): the new issuer is the whole core
--   old_dash_cut_new_guard_refuses_tail_is_name  the same, but the tail holds an instrument word and ends a company name (the rule's
--                                     cut.tail_is_name). KNOWN WRONG NON-CUT inside it: a real instrument ending in a legal form ("A2
--                                     Units Emerald JV LP") is refused too (229 contexts, all unpublished; case in int_label_split_cases)
--   old_cut_unbalanced_bracket        (L11 A1) the old cut at ' - ' splits inside a bracket, so the old issuer lacks the closing bracket and the old
--                                     instrument ends with it ("A (B" and "Class A Units)"); the new cut (the bracket guard) puts the bracket back
--                                     to the issuer: int_label_part keeps the issuer as the label's verbatim slice ("A (B", moved_bracket ')') and the
--                                     instrument without the bracket ("Class A Units"). Same issuer slice, the old instrument is the new one plus ')'.
--   old_pipe_cut_keeps_comma          (L11 A2) the old cut (the wrapper's own pattern, or the pipe split) leaves a comma at the end of the issuer, so a label printed "Issuer, | Instrument" keeps the
--                                     comma on the issuer; the new rule declares the comma a separator, so the issuer is the old issuer without its trailing comma.
--                                     L11 fix round 1 (ruling 39): the same cause for a comma that ends the core before a row number int_label cut off
--                                     ("Kaseya, Inc., 1"), in the whole-or-dash fund that now declares the comma; the name is kept so the reason key stays
--   old_instrument_keeps_rate_text_no_heading  (L11 A4) the head-format fund: the old instrument (production's pattern, cut only at the heading words
--                                     "Interest Rate" and "Maturity Date") keeps rate text that starts with a rate token and no such heading
--                                     ("... Term Loan S+600, 1.00% Floor"); the new instrument ends before the token, which is the rate_text part
--   old_first_dash_new_last_dash      (ruling 22) the core holds two or more ' - ': the old cut is at the first, the new at the last
--   number_before_dash_kept           the old strip removed a number before ' - '; int_label locates a trailing number only
-- NOT COMPARED (what RE2 cannot run), two funds, every context of each (counts 2026-11-28, scripts/text/q_l2f_old_new_reason.sql,
-- strip_skipped_contexts against all_contexts):
--   (1) the fund whose old issuer_name_strip_re uses look-around (its row number alternatives and JV labels): 51,411 of 51,411 contexts.
--       Its old cut here is the generic ' - ' split without the strip, so its issuer and instrument are still compared.
--   (2) the fund whose head rule's issuer pattern holds the industry placeholder: 7,929 of 7,929 contexts. Its head is cut at the
--       printed headings (owner 2026-11-27): its issuer is not compared, its instrument is, up to the rate text.
-- What this cannot show: that either cut is right. Two cuts can agree and both be wrong.

with w as (
    select json_extract_string(content, '$.cik') as cik
        , json_extract_string(content, '$.staging.strategy') as strat
        , json_extract_string(content, '$.staging.hierarchy_issuer_re') as iss_re
        , json_extract_string(content, '$.staging.hierarchy_instrument_re') as ins_re
        , regexp_extract(json_extract_string(content, '$.staging.hierarchy_condition_extra'), '_clean, ''(.*)''\)$', 1) as cond_re
        , json_extract_string(content, '$.dispatch.issuer_name_strip_re') as strip_re
        , coalesce(json_extract_string(content, '$.dispatch.issuer_name_strip_to_instrument') = 'true', false) as strip_to_instr
    from read_text('wrappers/*.json')
    where json_valid(content) and json_extract_string(content, '$.cik') is not null
)
, c as (
    select r.accession, r.context_id, r.cik, r.report_date, r.rule_id, trim(r.core) as c, w.*
        , w.strip_re is not null and not regexp_matches(w.strip_re, '\(\?[=!<]') as strip_ok
    from "warehouse"."main"."int_label_read" r join w on w.cik = r.cik
    where r.status = 'fund'
)
, b1 as (
    select c.*
        , case when strat = 'hierarchy_extract' and cond_re <> '' and regexp_matches(c, cond_re) then 'hierarchy'
               when len(string_split(c, '|')) >= 2 then 'pipe'
               when c like '% - %' then 'dash' else 'whole' end as branch
    from c
)
, b2 as (
    select b1.*
        , trim(case branch when 'hierarchy' then case when iss_re like '%MSD_INDUSTRY_LABELS%' then '' else regexp_extract(c, iss_re, 1) end
                           when 'pipe' then split_part(c, '|', 1) when 'dash' then split_part(c, ' - ', 1) else c end) as iss1
        , trim(case branch when 'hierarchy' then regexp_extract(c, ins_re, 1)
                           when 'pipe' then split_part(c, '|', 2) when 'dash' then substr(c, strpos(c, ' - ') + 3) else '' end) as ins1
    from b1
)
, b3 as (
    select b2.*
        , case when strip_ok then trim(regexp_replace(iss1, strip_re, '')) else iss1 end as iss2
        , case when strip_ok and strip_to_instr then trim(regexp_replace(regexp_extract(iss1, strip_re, 0), '^[\s,]+', '')) else '' end as moved
    from b2
)
, old as (
    select accession, context_id, cik, report_date, rule_id, c, branch, strip_re is not null and not strip_ok as strip_skipped
        , case when iss_re like '%MSD_INDUSTRY_LABELS%' and branch = 'hierarchy' then null else nullif(iss2, '') end as old_issuer
        , nullif(case when moved <> '' and ins1 = '' then moved when moved <> '' then moved || ' ' || ins1 else ins1 end, '') as old_instr
        , iss_re like '%MSD_INDUSTRY_LABELS%' and branch = 'hierarchy' as head_rule
    from b3
)
, new as (
    select p.accession, p.context_id
        , max(p.text) filter (where p.part = 'issuer') as new_issuer
        , max(p.text) filter (where p.part = 'instrument_text') as new_instr
    from "warehouse"."main"."int_label_part" p
    join "warehouse"."main"."stg_reading_rule" s on s.rule_id = p.rule_id and s.action = 'label_split'
    group by 1, 2
)
, j as (
    select o.*, n.new_issuer, n.new_instr
        , json_extract_string(s.parameter, '$.separators') as seps
        , json_extract_string(s.parameter, '$.cut.instrument_words') as cut_words
        , json_extract_string(s.parameter, '$.cut.tail_is_name') as cut_tail_is_name
        -- the text after the LAST ' - ' (the guard's tail; the rule cuts at the last separator)
        , trim(string_split(o.c, ' - ')[len(string_split(o.c, ' - '))]) as last_tail
        , regexp_replace(o.old_instr, '(?i)\s+(?:Interest\s+Rate|Maturity\s+Date)\s.*$', '') as old_instr_cut
    from old o join new n on n.accession = o.accession and n.context_id = o.context_id
    left join "warehouse"."main"."stg_reading_rule" s on s.rule_id = o.rule_id and s.action = 'label_split'
)
, d as (
    select j.*
        , case
            -- stated cause 1: the old last-comma cut lands inside a count (a comma between two digits) that the new cut keeps whole
            when branch = 'hierarchy' and regexp_matches(c, '\d,\d') and new_instr is not null
                 and regexp_matches(new_instr, '\d,\d') and old_issuer is distinct from new_issuer
                then 'old_cut_inside_a_count'
            -- stated cause 2: the old cut was at a dash and the rule in force declares no dash separator
            when branch = 'dash' and c like '% - %' and old_instr is not null and new_instr is null
                 and strpos(coalesce(seps, ''), ' - ') = 0
                then 'old_dash_cut_new_keeps_whole'
            -- stated cause 2b (ruling 22, split by cause in the final fix wave): the old cut was at the first ' - ' and the rule's guard refuses
            -- the cut at the last one, so the new issuer is the whole core and there is no instrument. Two causes: the tail holds no
            -- instrument word; or it holds one and ends a company name (the guard's tail_is_name, the only other refusal of a non-empty tail)
            when branch = 'dash' and c like '% - %' and old_instr is not null and new_instr is null
                 and strpos(coalesce(seps, ''), ' - ') > 0 and cut_words is not null and not regexp_matches(last_tail, cut_words)
                then 'old_dash_cut_new_guard_refuses_no_instrument_word'
            when branch = 'dash' and c like '% - %' and old_instr is not null and new_instr is null
                 and strpos(coalesce(seps, ''), ' - ') > 0 and cut_words is not null and regexp_matches(last_tail, cut_words)
                 and cut_tail_is_name is not null and regexp_matches(last_tail, cut_tail_is_name)
                then 'old_dash_cut_new_guard_refuses_tail_is_name'
            -- stated cause 2b2 (L11 A1): the old cut split inside a bracket and the new cut moved the closing bracket back to the issuer
            when branch = 'dash' and old_instr is not null and new_instr is not null
                 and new_issuer = old_issuer and old_instr = new_instr || ')'
                then 'old_cut_unbalanced_bracket'
            -- stated cause 2b3 (L11 A2): the old pipe cut leaves a comma at the end of the issuer; the new issuer is the same text without it
            when old_issuer is not null and new_issuer is not null and old_issuer like '%,'
                 and new_issuer = trim(regexp_replace(old_issuer, '\s*,\s*$', '')) and old_instr is not distinct from new_instr
                then 'old_pipe_cut_keeps_comma'
            -- (L11 fix round 1, ruling 39) the same comma at the end of a core that is cut at ' - ': the old instrument keeps it, the new does not
            when old_issuer is not distinct from new_issuer and old_instr like '%,' and new_instr is not null
                 and new_instr = trim(regexp_replace(old_instr, '\s*,\s*$', ''))
                then 'old_pipe_cut_keeps_comma'
            -- stated cause 2c (ruling 22): the core holds two or more ' - '; the old cut is at the first, the new cut at the last
            when branch = 'dash' and old_instr is not null and new_instr is not null and len(string_split(c, ' - ')) >= 3
                 and old_issuer is distinct from new_issuer
                then 'old_first_dash_new_last_dash'
            -- stated cause 3: the new instrument text begins with a phrase the old strip did not list (named below)
            when old_instr is null and new_instr is not null
                 and regexp_matches(new_instr, '(?i)^(?:unsecured\s+facility|senior\s+convertible\s+notes?|series\s+[a-z0-9-]+\s+units?|series\s+[a-z0-9-]+\s{2,}(?:preferred|common)|llc\s{2,}interest)')
                then 'new_instrument_phrase_old_lacked'
            -- stated cause 3b (L11 A4): the old instrument is the new one followed by rate text that starts with a rate token (letters, a plus sign,
            -- digits, or a percentage; the same token as the rate_text part of the head-format rule), with or without another spelling of "Interest Rate"
            -- (L11 fix round 1: the bare heading word "Interest" too, as the rule's rate text now starts there)
            when head_rule and old_instr_cut is not null and new_instr is not null and starts_with(old_instr_cut, new_instr)
                 and regexp_matches(trim(substr(old_instr_cut, length(new_instr) + 1)),
                     '(?i)^(?:(?:Interest\s+(?:Rate|Date|type)|Interest|Rate)\s*)?(?:[A-Za-z]{1,6}\s*\+\s*\d|\d+(?:\.\d+)?\s*%)')
                then 'old_instrument_keeps_rate_text_no_heading'
            -- stated cause 4: the old strip removed a number before ' - '; int_label locates a trailing number only
            when branch = 'dash' and regexp_replace(new_issuer, '\s+\d{1,2}$', '') = old_issuer and new_instr is not distinct from old_instr
                then 'number_before_dash_kept'
            else 'unexplained'
          end as reason
    from j
    where not ((head_rule or old_issuer is not distinct from new_issuer)
               and (case when head_rule then old_instr_cut else old_instr end) is not distinct from new_instr)
)
, ceiling as (
    select * from (values
    ('0001287750', 'old_cut_inside_a_count', 97), ('0001287750', 'old_pipe_cut_keeps_comma', 119), ('0001812554', 'new_instrument_phrase_old_lacked', 108), ('0001812554', 'old_dash_cut_new_keeps_whole', 40), ('0001803498', 'old_pipe_cut_keeps_comma', 24), ('0001803498', 'old_dash_cut_new_guard_refuses_no_instrument_word', 13), ('0001803498', 'old_cut_unbalanced_bracket', 42), ('0001803498', 'old_dash_cut_new_guard_refuses_tail_is_name', 229), ('0001803498', 'old_first_dash_new_last_dash', 30), ('0001837532', 'old_instrument_keeps_rate_text_no_heading', 170), ('0001838126', 'number_before_dash_kept', 4), ('0001838126', 'old_dash_cut_new_guard_refuses_no_instrument_word', 95)
    ) t(cik, reason, ceiling)
)
select d.cik, d.reason, count(*) as differs, coalesce(any_value(c.ceiling), 0) as ceiling, any_value(d.c) as example
from d left join ceiling c on c.cik = d.cik and c.reason = d.reason
group by d.cik, d.reason
