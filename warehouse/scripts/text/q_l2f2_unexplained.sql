-- Text slice L task L2 fix round 2: every label where the old and the new cut differ and no stated cause fits (reason unexplained), one line each. Read-only.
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
    from int_label_part p
    join stg_reading_rule s on s.rule_id = p.rule_id and s.action = 'label_split'
    group by 1, 2
)
, j as (
    select o.*, n.new_issuer, n.new_instr
        , json_extract_string(s.parameter, '$.separators') as seps
        , regexp_replace(o.old_instr, '(?i)\s+(?:Interest\s+Rate|Maturity\s+Date)\s.*$', '') as old_instr_cut
    from old o join new n on n.accession = o.accession and n.context_id = o.context_id
    left join stg_reading_rule s on s.rule_id = o.rule_id and s.action = 'label_split'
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
            -- stated cause 3: the new instrument text begins with a phrase the old strip did not list (named below)
            when old_instr is null and new_instr is not null
                 and regexp_matches(new_instr, '(?i)^(?:unsecured\s+facility|senior\s+convertible\s+notes?|series\s+[a-z0-9-]+\s+units?|series\s+[a-z0-9-]+\s{2,}(?:preferred|common)|llc\s{2,}interest)')
                then 'new_instrument_phrase_old_lacked'
            -- stated cause 4: the old strip removed a number before ' - '; int_label locates a trailing number only
            when branch = 'dash' and regexp_replace(new_issuer, '\s+\d{1,2}$', '') = old_issuer and new_instr is not distinct from old_instr
                then 'number_before_dash_kept'
            else 'unexplained'
          end as reason
    from j
    where not ((head_rule or old_issuer is not distinct from new_issuer)
               and (case when head_rule then old_instr_cut else old_instr end) is not distinct from new_instr)
)
select distinct right(cik, 4) || ' ' || report_date || ' | ' || c || ' || OLD iss=' || coalesce(old_issuer, '-') || ' ins=' || coalesce(case when head_rule then old_instr_cut else old_instr end, '-') || ' || NEW iss=' || coalesce(new_issuer, '-') || ' ins=' || coalesce(new_instr, '-') as r from d where reason = 'unexplained' order by 1
