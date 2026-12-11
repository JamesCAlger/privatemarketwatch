-- Slice I task I0 (f): the industry corrections (int_correction_screen field extracted_industry), one row each (CSV
-- docs/i0_industry_corrections.csv): fund, store, key (key_resolution and the target accession, context), quarter, value,
-- status today (screen outcome and reason; int_correction_application outcome and reason), whether the target is a
-- published position, the printed heading at the fund's industry level above it (Apollo 1, the others 0; cleaned as
-- q_i0_11) and production's extracted_industry on the target, and whether the value equals each (case-folded). A value
-- equal to the heading is consistency, not proof the correction is right.
with s as (
    select correction_id, store, cik, accession, context_id, report_date, key_resolution, target_role, value,
        screen_outcome, screen_reason
    from int_correction_screen where field = 'extracted_industry'
)
, a as (
    select correction_id, any_value(outcome) as app_outcome, any_value(reason) as app_reason
    from int_correction_application where field = 'extracted_industry' group by 1
)
, h as (
    select h.accession, h.context_id, r.cik,
        trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g')) as heading
    from int_position_heading h join int_row_corrected r using (accession, context_id)
    where h.heading_level = case when r.cik = '0001837532' then 1 else 0 end
)
, prod as (select accession_number as accession, src_context_id as context_id, extracted_industry as ind from stg_holdings)
select s.cik, s.store, s.key_resolution, s.report_date, s.accession, s.context_id, s.value,
    s.screen_outcome, s.screen_reason, a.app_outcome, a.app_reason,
    coalesce(r.is_published, false) as target_published, h.heading, pr.ind as prod_industry,
    case when h.heading is null then 'no_heading' when lower(h.heading) = lower(s.value) then 'equal' else 'differs' end as value_vs_heading,
    case when pr.ind is null then 'no_prod_value' when lower(pr.ind) = lower(s.value) then 'equal' else 'differs' end as value_vs_prod,
    s.correction_id
from s
left join a using (correction_id)
left join int_row_corrected r on r.accession = s.accession and r.context_id = s.context_id
left join h on h.accession = s.accession and h.context_id = s.context_id
left join prod pr on pr.accession = s.accession and pr.context_id = s.context_id
order by s.cik, s.value, s.report_date, s.context_id
