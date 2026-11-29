-- Text slice L measurements 3 and 5, 2026-11-26: per fund, existing wrapper patterns and production's issuer and
-- instrument against the printed cells. Assembled from q_l0_page_split_base.sql, q_l0_pattern_part.sql.txt and
-- q_l0_fund_summary_select.sql.txt. Read-only.
with pos as (
    select pp.cik, pp.report_date, pp.accession, pp.context_id, pp.table_index, pp.row_index, s.schedule_seq
        , cf.identifier_label as label
    from int_page_position pp
    join int_context_feature cf using (accession, context_id)
    join int_page_schedule s using (accession, table_index)
    where pp.is_published
)
, cols as (
    select accession, table_index, column_index
        , case when column_index = 0 then 'issuer' else 'instrument' end as role
    from (
        select accession, table_index, column_index, header_text
            , min(case when column_index > 0 and regexp_matches(lower(header_text), '^\s*(investment|commitment type)') then column_index end)
                over (partition by accession, table_index) as instr_col
        from int_page_column
    ) where column_index = 0 or column_index = instr_col
)
, cell_rows as (
    select cc.accession, cc.row_index, cc.table_index, max(cc.row_fact_count) as row_fact_count
        , nullif(trim(string_agg(case when c.role = 'issuer' then regexp_replace(cc.text, '\(\s*\d{1,3}\s*\)', '', 'g') end, ' ' order by cc.col_start)), '') as issuer_text
        , nullif(trim(string_agg(case when c.role = 'instrument' then regexp_replace(cc.text, '\(\s*\d{1,3}\s*\)', '', 'g') end, ' ' order by cc.col_start)), '') as instr_text
    from int_page_cell_column cc
    join cols c on c.accession = cc.accession and c.table_index = cc.table_index and c.column_index = cc.column_index
    where cc.shape <> 'footnote_mark'
    group by 1, 2, 3
)
, issuer_rows as (
    select r.accession, s.schedule_seq, r.row_index, r.issuer_text, r.row_fact_count
    from cell_rows r join int_page_schedule s using (accession, table_index)
    where r.issuer_text is not null and regexp_matches(r.issuer_text, '[A-Za-z]')
)
, own as (
    select p.*, r.issuer_text as own_issuer, r.instr_text, r.row_fact_count
    from pos p left join cell_rows r on r.accession = p.accession and r.row_index = p.row_index
)
, carried as (
    select o.*, ir.issuer_text as carried_issuer, ir.row_fact_count as carried_facts, o.row_index - ir.row_index as carried_dist
    from own o asof left join issuer_rows ir
        on ir.accession = o.accession and ir.schedule_seq = o.schedule_seq and o.row_index > ir.row_index
)
, hd as (
    select accession, context_id
        , max(text) filter (where heading_level = 0) as h0
        , max(text) filter (where heading_level = 1) as h1
        , max(text) filter (where heading_level = 2) as h2
        , max(text) filter (where heading_level = 3) as h3
    from int_position_heading where is_published group by 1, 2
)
, j as (
    select c.*, hd.h0, hd.h1, hd.h2, hd.h3
        , case when own_issuer is not null and regexp_matches(own_issuer, '[A-Za-z]') then 'own'
               when carried_issuer is not null and carried_facts > 0 then 'carried_row'
               when carried_issuer is not null then 'carried_heading'
               else 'none' end as issuer_source
        , case when own_issuer is not null and regexp_matches(own_issuer, '[A-Za-z]') then own_issuer else carried_issuer end as issuer_cell
        , trim(regexp_replace(trim(regexp_replace(coalesce(label, ''), '(?i)\s*\|\s*[^|]*(affiliat|controlled)[^|]*$', '')), '\s+\d{1,2}$', '')) as l0
    from carried c left join hd using (accession, context_id)
)
, n as (
    select j.*
        , regexp_replace(lower(l0), '[^a-z0-9]', '', 'g') as ln
        , regexp_replace(lower(coalesce(issuer_cell, '')), '[^a-z0-9]', '', 'g') as inn
        , regexp_replace(lower(regexp_replace(coalesce(instr_text, ''), '\s+\d{1,2}$', '')), '[^a-z0-9]', '', 'g') as nn
        , regexp_replace(lower(coalesce(h0, '')), '[^a-z0-9]', '', 'g') as h0n
        , regexp_replace(lower(coalesce(h1, '')), '[^a-z0-9]', '', 'g') as h1n
    from j
)
, k as (
    select n.*
        , case when inn <> '' then strpos(ln, inn) else 0 end as ipos
    from n
)
, cls as (
    select k.*
        , case when ipos = 0 then 'issuer_not_in_label'
               else case left(ln, ipos - 1)
                        when '' then 'none'
                        when h1n || h0n then 'h1+h0'
                        when h0n then 'h0'
                        when h1n then 'h1'
                        else 'other' end
          end as prefix_kind
        , case when ipos = 0 then null
               else case
                    when substr(ln, ipos + length(inn)) = '' then 'none'
                    when nn = '' then 'text_no_instr_cell'
                    when substr(ln, ipos + length(inn)) = nn then 'instr'
                    when starts_with(substr(ln, ipos + length(inn)), nn) then 'instr+more'
                    when starts_with(substr(ln, ipos + length(inn)), 'investmenttype' || nn) then 'itype+instr(+more)'
                    when strpos(substr(ln, ipos + length(inn)), nn) > 0 then 'other+instr'
                    else 'other' end
          end as rest_kind
        , instr_text is not null and regexp_matches(instr_text, '[A-Za-z]') as instr_own_cell
        , regexp_matches(coalesce(issuer_cell, ''), '(?i)\s[-\x{2013}]\s.*\b(units?|shares?|notes?|class|warrants?|preferred|stock|interests?|loan|equity|tranche)\b') as both_in_issuer_cell
        , regexp_matches(coalesce(h0, '') || ' ' || coalesce(h1, '') || ' ' || coalesce(h2, '') || ' ' || coalesce(h3, ''),
            '(?i)(first lien|second lien|unsecured|subordinated|equity|debt|structured|preferred|warrant|senior secured|loans?)') as instr_heading
    from k
)
-- The wrappers' existing label patterns, read from the wrapper copies in warehouse/wrappers/ (the loader does not load
-- these keys), applied as production applies them (text_fields_production_trace_2026-11-25.md section 2.2), with these
-- departures, all forced by DuckDB's regex engine (no lookaround) or by inputs the warehouse lacks:
--   * production strips affiliation segments with bdc_identifier.py's regexes; here the trailing pipe segment naming an
--     affiliation (same as the page body);
--   * BCRED issuer_name_strip_re uses lookbehinds: re-stated as "trailing 1-2 digits after a space, '.', ',', LLC, LP,
--     Inc, Ltd or Corp, unless the name ends 'CLO n'"; its JV-label alternatives are not applied (JV rows are unpublished);
--   * Ares instrument_description_strip_re uses a lookahead: re-stated as an exact doubled text;
--   * Apollo issuer_name_strip_re is 733 alternatives "^Brand (?=Legal name$)": re-stated as a pair list (an issuer equal
--     to "Brand Legal name", case-insensitive, becomes "Legal name");
--   * Apollo MSD_INDUSTRY_LABELS is a code constant in production: replaced by the alternation inside the wrapper's own
--     industry_from_identifier_re plus extra_industry_labels;
--   * the global split (issuer_instrument_split.json), bridges, casing vote and name normalisation are not applied.
, wj as (
    select
          json_extract_string(a.content, '$.staging.hierarchy_issuer_re') as a_iss_re
        , json_extract_string(a.content, '$.staging.hierarchy_instrument_re') as a_ins_re
        , regexp_extract(json_extract_string(a.content, '$.staging.hierarchy_condition_extra'), '_clean, ''(.*)''\)$', 1) as a_cond_re
        , json_extract_string(a.content, '$.dispatch.issuer_name_strip_re') as a_strip_re
        , json_extract_string(b.content, '$.dispatch.issuer_name_strip_re') as b_strip_re
        , json_extract_string(h.content, '$.dispatch.issuer_name_strip_re') as h_strip_re
        , replace(json_extract_string(p.content, '$.staging.hierarchy_issuer_re'), 'MSD_INDUSTRY_LABELS',
            regexp_extract(json_extract_string(p.content, '$.dispatch.industry_from_identifier_re'), '^\(\?i\)\^\\s\*\((.*)\)\\s$', 1)
            || '|' || (select string_agg(regexp_replace(regexp_replace(x, '([.()&+*?^$|\[\]-])', '\\\1', 'g'), ' ', '\\s+', 'g'), '|')
                       from (select unnest(from_json(json_extract(p.content, '$.staging.extra_industry_labels'), '["VARCHAR"]')) as x))) as p_iss_re
        , json_extract_string(p.content, '$.staging.hierarchy_instrument_re') as p_ins_re
        , regexp_extract(json_extract_string(p.content, '$.staging.hierarchy_condition_extra'), '_clean, ''(.*)''\)$', 1) as p_cond_re
    from read_text('wrappers/0001287750.json') a, read_text('wrappers/0001812554.json') b
        , read_text('wrappers/0001837532.json') p, read_text('wrappers/0001838126.json') h
)
, brand_pairs as (
    select distinct lower(regexp_replace(regexp_extract(alt, '^(?:\(\?i\)\(\?:\^)?(.*?)\\ \(\?=', 1), '\\(.)', '\1', 'g')) as brand
        , regexp_replace(regexp_extract(alt, '\(\?=(.*)\$\)\)?$', 1), '\\(.)', '\1', 'g') as legal
    from (select unnest(string_split(json_extract_string(content, '$.dispatch.issuer_name_strip_re'), '|^')) as alt
          from read_text('wrappers/0001837532.json'))
)
, g0 as (
    select cls.*, wj.*
        , trim(regexp_replace(coalesce(label, ''), '(?i)\s*\|\s*[^|]*(affiliat|controlled)[^|]*$', '')) as c
    from cls cross join wj
)
, g1 as (
    select g0.*
        , case
            when cik = '0001287750' and regexp_matches(c, a_cond_re) then 'hierarchy'
            when cik = '0001837532' and regexp_matches(c, p_cond_re) then 'hierarchy'
            when len(string_split(c, '|')) = 2 then 'pipe2'
            when len(string_split(c, '|')) > 2 then 'pipe3'
            when c like '% - %' then 'dash'
            else 'whole'
          end as pat_branch
    from g0
)
, g2 as (
    select g1.*
        , trim(case
            when pat_branch = 'hierarchy' and cik = '0001287750' then regexp_extract(c, a_iss_re, 1)
            when pat_branch = 'hierarchy' and cik = '0001837532' then regexp_extract(c, p_iss_re, 1)
            when pat_branch in ('pipe2', 'pipe3') then split_part(c, '|', 1)
            when pat_branch = 'dash' then split_part(c, ' - ', 1)
            else c end) as iss1
        , trim(case
            when pat_branch = 'hierarchy' and cik = '0001287750' then regexp_extract(c, a_ins_re, 1)
            when pat_branch = 'hierarchy' and cik = '0001837532' then regexp_extract(c, p_ins_re, 1)
            when pat_branch in ('pipe2', 'pipe3') then split_part(c, '|', 2)
            when pat_branch = 'dash' then substr(c, strpos(c, ' - ') + 3)
            else '' end) as ins1
    from g1
)
, g3 as (
    select g2.*
        , case cik
            when '0001287750' then a_strip_re
            when '0001812554' then b_strip_re
            when '0001838126' then h_strip_re
          end as strip_re
    from g2
)
, g4 as (
    select g3.*
        , case
            when cik = '0001803498' then
                case when regexp_matches(iss1, 'CLO\s*\d{1,2}$') then iss1
                     else trim(regexp_replace(iss1, '(\s|[.,]|LLC|LP|Inc|Ltd|Corp)\d{1,2}$', '\1')) end
            when strip_re is not null then trim(regexp_replace(iss1, strip_re, ''))
            else iss1 end as iss2
        , case when cik in ('0001287750', '0001812554') and strip_re is not null
               then trim(regexp_replace(regexp_extract(iss1, strip_re, 0), '^[\s,]+', '')) end as moved
    from g3
)
, g5 as (
    select g4.*
        , case when g4.cik = '0001837532' and bp.legal is not null then bp.legal else g4.iss2 end as pat_issuer
        , case
            when g4.moved is not null and g4.moved <> '' and g4.ins1 = '' then g4.moved
            when g4.moved is not null and g4.moved <> '' then g4.moved || ' ' || g4.ins1
            when g4.cik = '0001287750' and g4.ins1 = 'First lien senior secured loan First lien senior secured loan' then 'First lien senior secured loan'
            else g4.ins1 end as pat_instr
    from g4 left join brand_pairs bp on g4.cik = '0001837532' and lower(g4.iss2) = bp.brand || ' ' || lower(bp.legal)
)
, prod as (
    select s.accession, s.context_id, h.issuer_name, h.instrument_description, coalesce(h.corrected_fields, '') as corrected_fields
    from cmp_row_set s
    join stg_holdings h on h.accession_number = s.accession and h.src_context_id = coalesce(s.production_context_id, s.context_id)
    where s.basis = 'published' and s.side = 'both'
)
, cmpx as (
    select g5.*, prod.issuer_name, prod.instrument_description, prod.corrected_fields, prod.accession is not null as in_prod
        , regexp_replace(lower(pat_issuer), '[^a-z0-9]', '', 'g') as pin
        , regexp_replace(lower(regexp_replace(pat_instr, '\s+\d{1,2}$', '')), '[^a-z0-9]', '', 'g') as pnn
        , regexp_replace(lower(coalesce(prod.issuer_name, '')), '[^a-z0-9]', '', 'g') as rin
        , regexp_replace(lower(regexp_replace(coalesce(prod.instrument_description, ''), '\s+\d{1,2}$', '')), '[^a-z0-9]', '', 'g') as rnn
    from g5 left join prod using (accession, context_id)
)
, judged as (
    -- Page check per fund shape: Ares, Blue Owl, Apollo print the instrument in its own column; BCRED and HPS print one
    -- cell, so a cut inside it cannot be checked, only that the parts rebuild the cell. Apollo's instrument part keeps
    -- the label's rate text, so it is judged by "starts with the printed instrument".
    select cmpx.*
        , pin = inn as pat_issuer_page
        , case when cik in ('0001803498', '0001838126') then pin || pnn = inn
               when cik = '0001837532' then nn <> '' and starts_with(pnn, nn)
               else pnn = nn end as pat_instr_page
        , rin = inn as prod_issuer_page
        , case when cik in ('0001803498', '0001838126') then rin || rnn = inn
               when cik = '0001837532' then nn <> '' and starts_with(rnn, nn)
               else rnn = nn end as prod_instr_page
        , regexp_matches(corrected_fields, 'issuer_name') as prod_issuer_corrected
        , regexp_matches(corrected_fields, 'instrument_description') as prod_instr_corrected
    from cmpx
)
, fund as (
    select *
        -- "agrees with the page": Ares, Blue Owl, Apollo: issuer equals the issuer cell and instrument equals (Apollo:
        -- starts with) the instrument cell. BCRED, HPS: issuer and instrument put together equal the one printed cell.
        , case when cik in ('0001803498', '0001838126') then pat_instr_page else pat_issuer_page and pat_instr_page end as pat_ok
        , case when cik in ('0001803498', '0001838126') then prod_instr_page else prod_issuer_page and prod_instr_page end as prod_ok
    from judged
)
select cik, count(*) as positions
    , count(*) filter (where pat_issuer <> '' and pat_instr <> '') as pat_two_parts
    , count(*) filter (where pat_issuer = '') as pat_no_issuer
    , count(*) filter (where pat_ok) as pat_agrees_page
    , count(*) filter (where in_prod) as in_prod
    , count(*) filter (where in_prod and coalesce(issuer_name, '') <> '') as prod_issuer_filled
    , count(*) filter (where in_prod and coalesce(instrument_description, '') <> '') as prod_instr_filled
    , count(*) filter (where in_prod and prod_ok) as prod_agrees_page
    , count(*) filter (where in_prod and pat_ok) as pat_agrees_page_in_prod
    , count(*) filter (where in_prod and pin = rin and pnn = rnn) as pat_eq_prod
    , count(*) filter (where in_prod and pat_ok and not prod_ok) as pat_only_page
    , count(*) filter (where in_prod and prod_ok and not pat_ok) as prod_only_page
    , count(*) filter (where in_prod and not prod_ok and not pat_ok) as neither_page
    , count(*) filter (where in_prod and not prod_ok and not pat_ok and ipos = 0) as neither_issuer_not_in_label
    , count(*) filter (where in_prod and (prod_issuer_corrected or prod_instr_corrected)) as prod_corrected
    , count(*) filter (where in_prod and (prod_issuer_corrected or prod_instr_corrected) and prod_ok) as prod_corrected_agrees_page
from fund group by 1 order by 1
