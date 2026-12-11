-- Text slice I task I8: the industry shares reconcile to int_row_coverage per fund and report date. Error, ceiling 0. Runs in
-- the CI fixture too (it reads int_* models only).
-- Recounted here row by row, without the model's per-position reduction: int_row_coverage joined to each industry model on
-- (accession, context id). Fails where
--   the set of fund-periods differs from int_row_coverage's;
--   fair_value_abs (the denominator) differs from int_row_coverage's sum of abs(fair_value);
--   a share differs from the recount (numerator over that denominator) by more than 1e-9, or one is null and the other not;
--   the three route shares do not sum to industry_share_checked (within 1e-9).
with recount as (
    select
        c.cik
        , c.report_date
        , sum(abs(c.fair_value)) as den
        , sum(abs(c.fair_value)) filter (where i.industry_text is not null) as n_printed
        , sum(abs(c.fair_value)) filter (where i.industry_filled is not null) as n_filled
        , sum(abs(c.fair_value)) filter (where i.grade = 'checked') as n_checked
        , sum(abs(c.fair_value)) filter (where i.grade = 'checked' and r.checked_by = 'label') as n_label
        , sum(abs(c.fair_value)) filter (where i.grade = 'checked' and r.checked_by = 'member_string') as n_member_string
        , sum(abs(c.fair_value)) filter (where i.grade = 'checked' and r.checked_by = 'member_rule') as n_member_rule
        , sum(abs(c.fair_value)) filter (where g.text_gics_sector is not null) as n_text_sector
        , sum(abs(c.fair_value)) filter (where k.company_gics_sector is not null) as n_company_sector
    from {{ ref('int_row_coverage') }} c
    left join {{ ref('int_industry_corrected') }} i on i.accession = c.accession and i.context_id = c.context_id
    left join {{ ref('int_industry_read') }} r on r.accession = c.accession and r.context_id = c.context_id
    left join {{ ref('int_industry_gics') }} g on g.accession = c.accession and g.context_id = c.context_id
    left join {{ ref('int_industry_company_gics') }} k on k.accession = c.accession and k.context_id = c.context_id
    group by 1, 2
)

, expected as (
    select cik, report_date, den
        , coalesce(n_printed, 0) / nullif(den, 0) as printed
        , coalesce(n_filled, 0) / nullif(den, 0) as filled
        , coalesce(n_checked, 0) / nullif(den, 0) as checked
        , coalesce(n_label, 0) / nullif(den, 0) as checked_label
        , coalesce(n_member_string, 0) / nullif(den, 0) as checked_member_string
        , coalesce(n_member_rule, 0) / nullif(den, 0) as checked_member_rule
        , coalesce(n_text_sector, 0) / nullif(den, 0) as text_sector
        , coalesce(n_company_sector, 0) / nullif(den, 0) as company_sector
    from recount
)

, compared as (
    select coalesce(e.cik, s.cik) as cik, coalesce(e.report_date, s.report_date) as report_date
        , e.cik is null as missing_in_coverage, s.cik is null as missing_in_model
        , s.fair_value_abs, e.den
        , list_filter([
            case when (s.industry_share_printed is null) <> (e.printed is null) or abs(s.industry_share_printed - e.printed) > 1e-9 then 'printed' end
            , case when (s.industry_share_filled is null) <> (e.filled is null) or abs(s.industry_share_filled - e.filled) > 1e-9 then 'filled' end
            , case when (s.industry_share_checked is null) <> (e.checked is null) or abs(s.industry_share_checked - e.checked) > 1e-9 then 'checked' end
            , case when (s.industry_share_checked_label is null) <> (e.checked_label is null)
                     or abs(s.industry_share_checked_label - e.checked_label) > 1e-9 then 'checked_label' end
            , case when (s.industry_share_checked_member_string is null) <> (e.checked_member_string is null)
                     or abs(s.industry_share_checked_member_string - e.checked_member_string) > 1e-9 then 'checked_member_string' end
            , case when (s.industry_share_checked_member_rule is null) <> (e.checked_member_rule is null)
                     or abs(s.industry_share_checked_member_rule - e.checked_member_rule) > 1e-9 then 'checked_member_rule' end
            , case when (s.industry_share_text_sector is null) <> (e.text_sector is null)
                     or abs(s.industry_share_text_sector - e.text_sector) > 1e-9 then 'text_sector' end
            , case when (s.industry_share_company_sector is null) <> (e.company_sector is null)
                     or abs(s.industry_share_company_sector - e.company_sector) > 1e-9 then 'company_sector' end
            , case when abs(s.industry_share_checked_label + s.industry_share_checked_member_string + s.industry_share_checked_member_rule
                            - s.industry_share_checked) > 1e-9 then 'routes_do_not_sum_to_checked' end
          ], x -> x is not null) as shares_differ
    from expected e
    full join {{ ref('int_industry_fund_period_share') }} s on s.cik = e.cik and s.report_date = e.report_date
)

select *
from compared
where missing_in_coverage or missing_in_model
   or fair_value_abs is distinct from den
   or len(shares_differ) > 0
