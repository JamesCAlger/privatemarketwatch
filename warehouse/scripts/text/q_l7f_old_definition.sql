-- Text slice L measurement 7, 2026-11-26: candidate constraints for label parts, run as counts (none blocks). Assembled
-- from q_l0_page_split_base.sql and q_l0_constraint_select.sql.txt. Read-only.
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
, ck as (
    -- instrument text: the printed instrument cell where the table has one (Ares, Blue Owl, Apollo); else the headings
    -- above the position (BCRED, HPS print the kind as a section heading) plus the label's text after " - ".
    select cls.*, cf.has_principal, cf.has_shares, cf.has_rate, cf.has_spread, cf.has_maturity, cf.has_pik_rate
        , case when instr_own_cell then instr_text
               else concat_ws(' ', h1, h2, h3, case when l0 like '% - %' then substr(l0, strpos(l0, ' - ') + 3) end) end as kind_text
    from cls join int_context_feature cf using (accession, context_id)
)
, ck2 as (
    select *
        , regexp_matches(coalesce(kind_text, ''), '(?i)\b(loans?|debt|notes?|bonds?|revolv\w*|term|delayed draw|lien|debentures?|facility)\b') as debt_word
        , regexp_matches(coalesce(kind_text, ''), '(?i)\b(units?|shares?|stock|equity|warrants?|interests?|preferred|common|membership|partnership)\b') as equity_word
    from ck
)
select cik, count(*) as positions
    , count(*) filter (where debt_word) as debt_word
    , count(*) filter (where debt_word and not has_principal and not has_rate and not has_spread) as debt_word_no_debt_fact
    , count(*) filter (where equity_word and not debt_word) as equity_only_word
    , count(*) filter (where equity_word and not debt_word and (has_spread or has_principal)) as equity_word_with_spread_or_principal
    , count(*) filter (where not debt_word and not equity_word) as no_kind_word
    , count(*) filter (where not debt_word and not equity_word and has_spread) as no_kind_word_with_spread
    , count(*) filter (where issuer_source = 'carried_row') as carried_issuer
    , count(*) filter (where issuer_source = 'carried_row' and ipos = 1) as carried_issuer_starts_label
from ck2 group by 1 order by 1
