-- Text slice L task L2 fix round 1: the labels where the old cut and the new cut differ (see q_l2f_old_new.sql), one distinct
-- signature per line with a count. Read-only.
-- label of every context in the rule's date range. One line per difference signature. Read-only.
-- Old patterns that use look-around cannot run in RE2 and are skipped (the strip of one fund). An industry placeholder in
-- the hierarchy issuer pattern is not run either (that fund's head is cut at the printed headings, owner 2026-11-27):
-- its issuer is not compared; its instrument is, up to the rate text.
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
    select * from j where not ((head_rule or old_issuer is not distinct from new_issuer)
        and (case when head_rule then old_instr_cut else old_instr end) is not distinct from new_instr)
)
select right(cik, 4) || ' ' || branch || ' n=' || n || ' | ' || c || ' || OLD iss=' || coalesce(old_issuer, '-') || ' ins=' || coalesce(case when head_rule then old_instr_cut else old_instr end, '-')
    || ' || NEW iss=' || coalesce(new_issuer, '-') || ' ins=' || coalesce(new_instr, '-') as r
from (select *, count(*) over (partition by cik, branch, regexp_replace(c, '[A-Za-z0-9]', 'x', 'g')) as n, row_number() over (partition by cik, branch order by hash(c)) as rk from d) where rk <= 12
order by cik, branch, rk
