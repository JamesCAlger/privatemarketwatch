-- Text slice I task I2 (2026-12-07): the industry of each published position. One row per position published after corrections
-- (int_row_corrected is_published, all quarters): (accession, context_id).
--
-- Named int_industry_read, not int_text_industry_read (controller ruling 2026-12-07 on the I2 question, slice C ruling 17
-- precedent): it sits on the corrected side (its population is int_row_corrected, which reaches production through the
-- correction keys, and its last fill step reads production), so it may not carry the int_text_ prefix that
-- pytests/test_text_models_no_production.py guards. The guard is unchanged.
--
-- Two values, never mixed:
--   industry_text   ONLY what the page (or the label, below) prints for the position, through the fund's industry_heading rule:
--                   the heading read of int_industry_heading_match, or of int_industry_corrected_page for a position the page read
--                   has no heading for. NEVER a production value: production enters only the production step of industry_filled
--                   (test int_industry_read_text_from_page).
--   industry_filled the value the marts use: industry_text where printed, else owner answer 4 (2026-12-02), in this order:
--                   issuer_same_filing, issuer_other_filing, production, else empty with the reason. See the yml.
-- int_row_corrected is read for the population only (which positions are published) and the fund and date.
-- Grade: untested on every row (task I3 raises rows in tied industry blocks to checked). Agreement of the page, the label or
-- production is consistency, not correctness.
with pos as (
    select accession, context_id, cik, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, page as (
    select * from {{ ref('int_industry_heading_match') }}
)

, corrected_page as (
    select * from {{ ref('int_industry_corrected_page') }}
)

, chosen as (
    -- the page read leads; the corrected page read is taken only where the page read found no heading at the rule's level
    select p.accession, p.context_id, p.cik, p.report_date
        , m.heading_reading = 'no_heading_at_level' and c.heading_text_printed is not null as use_corrected
        , m.heading_text as page_heading_text
        , m.heading_key as page_heading_key
        , c.heading_text as corrected_page_heading_text
        , c.heading_key as corrected_page_heading_key
        , m.rule_id
        , m.heading_level
        , m.heading_reading as m_reading, c.heading_reading as c_reading
        , m.not_industry_kind as m_kind, c.not_industry_kind as c_kind
        , m.heading_text_printed as m_printed, c.heading_text_printed as c_printed
        , m.industry_text as m_industry, c.industry_text as c_industry
    from pos p
    join page m on m.accession = p.accession and m.context_id = p.context_id
    left join corrected_page c on c.accession = p.accession and c.context_id = p.context_id
)

, heading_read as (
    select accession, context_id, cik, report_date, rule_id, heading_level, page_heading_text, corrected_page_heading_text
        , page_heading_key, corrected_page_heading_key
        , case when use_corrected then 'corrected_page' else 'page' end as read_by
        , case when use_corrected then c_reading else m_reading end as heading_reading
        , case when use_corrected then c_kind else m_kind end as not_industry_kind
        , case when use_corrected then c_printed else m_printed end as heading_text_printed
        , case when use_corrected then corrected_page_heading_text else page_heading_text end as heading_text
        , case when use_corrected then corrected_page_heading_key else page_heading_key end as heading_key
        , case when use_corrected then c_industry else m_industry end as heading_industry_text
    from chosen
)

, label as (
    -- the label's heading part at the rule's industry level (int_label_part part heading_text; only funds whose labels are cut at
    -- the printed headings have one: one fund on 2026-12-07)
    select h.accession, h.context_id
        , {{ industry_text('l.text') }} as label_text
        , {{ page_heading_key('l.text') }} as label_key
        , l.rule_id as label_rule_id
        , n.heading_key is not null as label_not_industry
    from heading_read h
    join {{ ref('int_label_part') }} l
        on l.accession = h.accession and l.context_id = h.context_id and l.part = 'heading_text' and l.level = h.heading_level
    left join {{ ref('int_industry_heading_not_industry') }} n
        on n.rule_id = h.rule_id and n.heading_key = {{ page_heading_key('l.text') }}
    where nullif(trim(l.text), '') is not null
)

, text_read as (
    select h.*
        , l.label_text, l.label_key, l.label_rule_id, coalesce(l.label_not_industry, false) as label_not_industry
        , case
            when h.heading_reading = 'industry' then h.heading_industry_text
            when h.heading_reading = 'no_heading_at_level' and l.label_text is not null and not l.label_not_industry then l.label_text
          end as industry_text
        , case
            when h.heading_reading = 'industry' then 'heading'
            when h.heading_reading = 'no_heading_at_level' and l.label_text is not null and not l.label_not_industry then 'label'
          end as industry_source
        , case
            when l.label_text is null or h.heading_text is null then null
            when l.label_key = h.heading_key then 'agree'
            else 'differ'
          end as label_check
        , case
            when h.page_heading_text is null or h.corrected_page_heading_text is null then null
            when h.page_heading_key = h.corrected_page_heading_key then 'agree'
            else 'differ'
          end as corrected_page_check
    from heading_read h
    left join label l on l.accession = h.accession and l.context_id = h.context_id
)

, issuer as (
    -- the issuer the warehouse reads for the position after corrections (slice L, int_name_corrected); matched case-folded,
    -- nothing else: a different spelling is a different issuer
    select accession, context_id, value as issuer, lower(value) as issuer_key
    from {{ ref('int_name_corrected') }}
    where field = 'issuer' and value is not null
)

, read_issuer as (
    select r.*, i.issuer, i.issuer_key
    from text_read r
    left join issuer i on i.accession = r.accession and i.context_id = r.context_id
)

, issuer_in_filing as (
    -- per fund, filing and issuer: the distinct printed industries (industry_text) of the issuer's positions in that filing
    select cik, accession, report_date, issuer_key
        , count(distinct industry_text) as industries
        , min(industry_text) as industry
    from read_issuer
    where industry_text is not null and issuer_key is not null
    group by cik, accession, report_date, issuer_key
)

, need as (
    select accession, context_id, cik, report_date, issuer_key
    from read_issuer
    where industry_text is null and issuer_key is not null
)

, same_filing as (
    select n.accession, n.context_id, f.industries, f.industry
    from need n
    join issuer_in_filing f on f.cik = n.cik and f.accession = n.accession and f.issuer_key = n.issuer_key
)

, other_filing as (
    -- the fund's nearest other filing (by report date; on equal distance the earlier date, then the lower accession) in which
    -- the issuer sits under a printed industry
    select n.accession, n.context_id, f.accession as from_accession, f.industries, f.industry
    from need n
    join issuer_in_filing f on f.cik = n.cik and f.issuer_key = n.issuer_key and f.accession <> n.accession
    qualify row_number() over (
        partition by n.accession, n.context_id
        order by abs(date_diff('day', f.report_date, n.report_date)), f.report_date, f.accession) = 1
)

, production as (
    -- production's industry for the row: used ONLY in the production step of industry_filled
    select accession_number as accession, src_context_id as context_id, nullif(trim(extracted_industry), '') as industry
    from {{ ref('stg_holdings') }}
)

, filled as (
    select r.*
        , s.industries as same_filing_industries
        , o.industries as other_filing_industries
        , o.from_accession as other_filing_accession
        , pr.accession is not null as production_has_row
        , case
            when r.industry_text is not null then 'printed'
            when s.industries = 1 then 'issuer_same_filing'
            when o.industries = 1 then 'issuer_other_filing'
            when pr.industry is not null then 'production'
          end as industry_fill_source
        , case
            when r.industry_text is not null then r.industry_text
            when s.industries = 1 then s.industry
            when o.industries = 1 then o.industry
            else pr.industry
          end as industry_filled
    from read_issuer r
    left join same_filing s on s.accession = r.accession and s.context_id = r.context_id
    left join other_filing o on o.accession = r.accession and o.context_id = r.context_id
    left join production pr on pr.accession = r.accession and pr.context_id = r.context_id
)

select
    accession
    , context_id
    , cik
    , report_date
    , industry_text
    , industry_source
    , rule_id
    , heading_level
    , 'untested' as grade
    , case
        when industry_text is not null then 'read'
        when heading_reading = 'no_heading_at_level' and label_not_industry then 'label_not_industry'
        else heading_reading
      end as status
    , not_industry_kind
    , read_by
    , heading_text_printed
    , heading_text
    , heading_key
    , page_heading_text
    , corrected_page_heading_text
    , corrected_page_check
    , label_text
    , label_rule_id
    , label_check
    , issuer
    , industry_filled
    , industry_fill_source
    , case when industry_fill_source = 'issuer_other_filing' then other_filing_accession end as fill_from_accession
    -- fill steps reached and left empty because the issuer sits under more than one industry in that filing ('+' between two)
    , nullif(concat_ws('+'
        , case when industry_text is null and same_filing_industries > 1 then 'issuer_same_filing' end
        , case when industry_text is null and coalesce(same_filing_industries, 0) <> 1 and other_filing_industries > 1
               then 'issuer_other_filing' end), '') as fill_skipped
    , case
        when industry_filled is not null then null
        when production_has_row then 'no_issuer_industry_production_empty'
        else 'no_issuer_industry_production_no_row'
      end as fill_empty_reason
from filled
