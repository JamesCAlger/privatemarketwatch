-- Text slice I task I2 (2026-12-07): the industry of each published position, before the grade. One row per position published
-- after corrections (int_row_corrected is_published, all quarters): (accession, context_id).
--
-- Task I3 (2026-12-07): the body of task I2's int_industry_read, moved here unchanged except that the grade column is gone. The
-- industry block check (int_industry_block) reads the positions' industry_text from here, and int_industry_read adds the grade
-- from int_industry_block; one model could not do both without a cycle. Named without the int_text_ prefix for the reason
-- int_industry_read gives (controller ruling 2026-12-07; pytests/test_text_models_no_production.py).
--
-- Two values, never mixed:
--   industry_text   ONLY what the page (or the label, below) prints for the position, through the fund's industry_heading rule:
--                   the heading read of int_industry_heading_match, or of int_industry_corrected_page for a position the page read
--                   has no heading for. Never a production value (test int_industry_read_text_from_page).
--   industry_filled the value the marts use: industry_text where printed, else owner answer 4 (2026-12-02) without its
--                   production step (owner decision 2026-12-07: no fill from production), in this order: issuer_same_filing,
--                   issuer_other_filing, else empty with the reason. See the yml. Production's industry is not read here; task I7
--                   compares it.
-- int_row_corrected is read for the population only (which positions are published) and the fund and date.
-- Task I6 (2026-12-07): the printed part (the CTEs pos to text_read) is macro industry_printed_read, moved there unchanged so that
-- int_correction_industry tests the industry corrections against the same definition without reading this model (its fill reads
-- int_name_corrected, which reads int_correction_application: a cycle).
-- Slice 6 S2 follow-up (2026-12-14, owner ruling: every value names the rule that gave it). Two new columns, nothing else changed:
--   industry_rule_id         the rule that gave industry_text: the industry_heading rule (rule_id) where industry_source is heading,
--                            the label-part rule (label_rule_id) where it is label; null where industry_text is null
--   industry_filled_rule_id  the rule that gave industry_filled: industry_rule_id where printed; for a fill, the industry_rule_id of
--                            the issuer's printed positions in the filing the value is copied from (all carry the one industry), the
--                            distinct ids sorted and joined with ';'. The fill step itself (owner answer 4) has no rule row; the
--                            copied text does. Null where industry_filled is null.
with text_read as (
    {{ industry_printed_read() }}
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
        , case r.industry_source when 'heading' then r.rule_id when 'label' then r.label_rule_id end as industry_rule_id
    from text_read r
    left join issuer i on i.accession = r.accession and i.context_id = r.context_id
)

, issuer_in_filing as (
    -- per fund, filing and issuer: the distinct printed industries (industry_text) of the issuer's positions in that filing
    select cik, accession, report_date, issuer_key
        , count(distinct industry_text) as industries
        , min(industry_text) as industry
        , nullif(array_to_string(list_sort(list(distinct industry_rule_id) filter (where industry_rule_id is not null)), ';'), '')
            as industry_rule_ids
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
    select n.accession, n.context_id, f.industries, f.industry, f.industry_rule_ids
    from need n
    join issuer_in_filing f on f.cik = n.cik and f.accession = n.accession and f.issuer_key = n.issuer_key
)

, other_filing as (
    -- the fund's nearest other filing (by report date; on equal distance the earlier date, then the lower accession) in which
    -- the issuer sits under a printed industry
    select n.accession, n.context_id, f.accession as from_accession, f.industries, f.industry, f.industry_rule_ids
    from need n
    join issuer_in_filing f on f.cik = n.cik and f.issuer_key = n.issuer_key and f.accession <> n.accession
    qualify row_number() over (
        partition by n.accession, n.context_id
        order by abs(date_diff('day', f.report_date, n.report_date)), f.report_date, f.accession) = 1
)

, filled as (
    select r.*
        , s.industries as same_filing_industries
        , o.industries as other_filing_industries
        , o.from_accession as other_filing_accession
        , case
            when r.industry_text is not null then 'printed'
            when s.industries = 1 then 'issuer_same_filing'
            when o.industries = 1 then 'issuer_other_filing'
          end as industry_fill_source
        , case
            when r.industry_text is not null then r.industry_text
            when s.industries = 1 then s.industry
            when o.industries = 1 then o.industry
          end as industry_filled
        , case
            when r.industry_text is not null then r.industry_rule_id
            when s.industries = 1 then s.industry_rule_ids
            when o.industries = 1 then o.industry_rule_ids
          end as industry_filled_rule_id
    from read_issuer r
    left join same_filing s on s.accession = r.accession and s.context_id = r.context_id
    left join other_filing o on o.accession = r.accession and o.context_id = r.context_id
)

, out as (
    select
        accession
        , context_id
        , cik
        , report_date
        , industry_text
        , industry_source
        , rule_id
        , heading_level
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
        , industry_rule_id
        , industry_filled_rule_id
    from filled
)

select * exclude (industry_rule_id, industry_filled_rule_id)
    , case
        when industry_filled is not null then null
        when issuer is null then 'no_issuer_name'
        when fill_skipped is not null then 'issuer_under_several_industries'
        else 'no_issuer_under_an_industry'
      end as fill_empty_reason
    , industry_rule_id
    , industry_filled_rule_id
from out
