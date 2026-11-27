-- Text slice L task L2 fix round 1 (controller ruling 13 and the review): the cut of each label_split rule against the cut
-- of the pattern it was restated from. The OLD cut is production's pattern in the wrapper copy (staging.hierarchy_extract,
-- dispatch.issuer_name_strip_re and the generic pipe and ' - ' splits, applied in production's order, as
-- scripts/text/q_l0_wrapper_patterns.sql applied them to the label) run on the label's CORE text; the NEW cut is
-- int_label_part (issuer and instrument_text). Over EVERY context of a fund that a fund rule reads, not only published
-- positions. A label where the two cuts differ is given a reason; each reason has a ceiling (var label_split_old_new_max,
-- keyed by reason; no key is ceiling 0, so `unexplained` is always 0). The test fails if a reason rises over its ceiling.
--   old_cut_inside_a_count            the old last-comma cut splits a count ("124,300 shares"); the new pattern does not
--   old_dash_cut_new_keeps_whole      the old generic split cuts at ' - ' where the new format has no dash cut
--   new_instrument_phrase_old_lacked  the new rule cuts an instrument phrase the old strip did not list (Unsecured facility)
--   number_before_dash_kept           the old strip removed a number before ' - '; int_label locates a trailing number only
-- Skipped, by what RE2 cannot run: an old pattern with look-around (one fund's strip, a row-number pattern that is now
-- int_label's) and the industry placeholder in the head rule's issuer pattern (that fund's head is cut at the printed
-- headings, owner 2026-11-27): its issuer is not compared, its instrument is, up to the rate text.
-- What this cannot show: that either cut is right. Two cuts can agree and both be wrong.
{{ config(enabled=not var('ci_fixture', false)) }}
with w as (
    select json_extract_string(content, '$.cik') as cik
        , json_extract_string(content, '$.staging.strategy') as strat
        , json_extract_string(content, '$.staging.hierarchy_issuer_re') as iss_re
        , json_extract_string(content, '$.staging.hierarchy_instrument_re') as ins_re
        , regexp_extract(json_extract_string(content, '$.staging.hierarchy_condition_extra'), '_clean, ''(.*)''\)$', 1) as cond_re
        , json_extract_string(content, '$.dispatch.issuer_name_strip_re') as strip_re
        , coalesce(json_extract_string(content, '$.dispatch.issuer_name_strip_to_instrument') = 'true', false) as strip_to_instr
    from read_text('{{ var("wrappers_dir") }}/*.json')
    where json_valid(content) and json_extract_string(content, '$.cik') is not null
)
, c as (
    select r.accession, r.context_id, r.cik, r.report_date, trim(r.core) as c, w.*
        , w.strip_re is not null and not regexp_matches(w.strip_re, '\(\?[=!<]') as strip_ok
    from int_label_read r join w on w.cik = r.cik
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
    select accession, context_id, cik, report_date, c, branch
        , case when iss_re like '%MSD_INDUSTRY_LABELS%' and branch = 'hierarchy' then null else nullif(iss2, '') end as old_issuer
        , nullif(case when moved <> '' and ins1 = '' then moved when moved <> '' then moved || ' ' || ins1 else ins1 end, '') as old_instr
        , iss_re like '%MSD_INDUSTRY_LABELS%' and branch = 'hierarchy' as head_rule
    from b3
)
, new as (
    select p.accession, p.context_id
        , max(p.text) filter (where p.part = 'issuer') as new_issuer
        , max(p.text) filter (where p.part = 'instrument_text') as new_instr
    from int_label_part p
    join stg_reading_rule s on s.rule_id = p.rule_id and s.action = 'label_split'
    group by 1, 2
)
, j as (
    select o.*, n.new_issuer, n.new_instr
        , regexp_replace(o.old_instr, '(?i)\s+(?:Interest\s+Rate|Maturity\s+Date)\s.*$', '') as old_instr_cut
    from old o join new n on n.accession = o.accession and n.context_id = o.context_id
)
, d as (
    select j.*
        , case
            when branch = 'hierarchy' and regexp_matches(c, '\d,\d') and new_instr is not null and old_issuer is distinct from new_issuer
                then 'old_cut_inside_a_count'
            when branch = 'dash' and new_instr is null and old_instr is not null then 'old_dash_cut_new_keeps_whole'
            when old_instr is null and new_instr is not null then 'new_instrument_phrase_old_lacked'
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
    {% for k, v in var('label_split_old_new_max').items() %}('{{ k }}', {{ v }}){% if not loop.last %}, {% endif %}{% endfor %}
    ) t(reason, ceiling)
)
select d.reason, count(*) as differs, coalesce(any_value(c.ceiling), 0) as ceiling, any_value(d.c) as example
from d left join ceiling c on c.reason = d.reason
group by d.reason
having count(*) > coalesce(any_value(c.ceiling), 0)
