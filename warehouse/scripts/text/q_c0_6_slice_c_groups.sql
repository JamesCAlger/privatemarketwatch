-- C0 section 6: (fair_value sums every quarter the group's rows appear in; fair_value_latest_quarter is the part in the fund's latest quarter) the four row groups slice C is meant to settle, re-identified on the current database, with count and fair value per fund (kind 'summary'), the ten most common printed instrument texts (kind 'instrument_text') and the ten most common heading paths (kind 'heading_path', headings joined by ' > ' from level 0 up) per group.
--   g1_d17_unit_principals : cmp_amount, basis published, field principal_amount, cause owner_review (decision D17; recorded 166 = 107 unverified unit counts + 59 par_tagged_as_units).
--   g2_pik_only_rates : cmp_rate, basis published, field interest_rate, cause_detail printed_rate_type_and_loan_class_not_read (recorded 406).
--   g3_pik_coupon_all_in_on_equity : published positions with an all-in rate from a whole PIK coupon (int_text_rate_read all_in_source pik_coupon), where production holds no interest rate and its class is preferred equity, common equity or fund (recorded 893 = 711 + 173 + 9); same join as review_p3_r3_ares_pik.sql.
--   g4_clo_units_principal_emptied : cmp_amount, basis published, field principal_amount, cause old_wrong, cause_detail principal_emptied_before_section_reclass (decision D27; recorded 14).
with g1 as (
  select 'g1_d17_unit_principals' grp, accession, context_id from cmp_amount
  where basis = 'published' and field = 'principal_amount' and cause = 'owner_review'
),
g2 as (
  select 'g2_pik_only_rates' grp, accession, context_id from cmp_rate
  where basis = 'published' and field = 'interest_rate' and cause_detail = 'printed_rate_type_and_loan_class_not_read'
),
g3 as (
  select 'g3_pik_coupon_all_in_on_equity' grp, r.accession, r.context_id
  from int_text_rate_read r
  join (select distinct accession, context_id, production_context_id from cmp_row_set where side = 'both' and basis = 'published') s
    on s.accession = r.accession and s.context_id = r.context_id
  join stg_holdings h on h.accession_number = s.accession and h.src_context_id = coalesce(s.production_context_id, s.context_id)
  where r.is_published and r.all_in_source = 'pik_coupon' and r.all_in_rate is not null and h.interest_rate is null
    and h.asset_category in ('EQUITY_PREFERRED', 'EQUITY_COMMON', 'FUND')
),
g4 as (
  select 'g4_clo_units_principal_emptied' grp, accession, context_id from cmp_amount
  where basis = 'published' and field = 'principal_amount' and cause = 'old_wrong' and cause_detail = 'principal_emptied_before_section_reclass'
),
g as (select distinct * from (select * from g1 union all select * from g2 union all select * from g3 union all select * from g4)),
pos as (select accession, context_id, cik, report_date from int_row_corrected where is_published),
fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value'),
it as (select accession, context_id, value as instrument from int_name_corrected where field = 'instrument_text'),
hp as (select accession, context_id, string_agg(regexp_replace(text, '\s*\(continued\)?', '', 'gi'), ' > ' order by heading_level) path from int_position_heading group by all),
x as (
  select g.grp, pos.cik, pos.report_date, (select max(p2.report_date) from pos p2 where p2.cik = pos.cik) as fund_latest, g.accession, g.context_id, fv.fair_value, coalesce(it.instrument, '(no instrument text)') instrument, coalesce(hp.path, '(no heading)') path
  from g join pos using (accession, context_id) left join fv using (accession, context_id) left join it using (accession, context_id) left join hp using (accession, context_id)
),
s as (select grp, 'summary' kind, cik as label_cik, '' as label, count(*) n, sum(fair_value) fair_value, sum(fair_value) filter (where report_date = fund_latest) as fair_value_latest_quarter, min(report_date) first_quarter, max(report_date) last_quarter from x group by grp, cik),
t as (select grp, 'instrument_text' kind, '' label_cik, instrument as label, count(*) n, sum(fair_value) fair_value, sum(fair_value) filter (where report_date = fund_latest) as fair_value_latest_quarter, min(report_date) first_quarter, max(report_date) last_quarter from x group by grp, instrument),
h as (select grp, 'heading_path' kind, '' label_cik, path as label, count(*) n, sum(fair_value) fair_value, sum(fair_value) filter (where report_date = fund_latest) as fair_value_latest_quarter, min(report_date) first_quarter, max(report_date) last_quarter from x group by grp, path)
select * from s
union all select * from (select * from t qualify row_number() over (partition by grp order by n desc, label) <= 10)
union all select * from (select * from h qualify row_number() over (partition by grp order by n desc, label) <= 10)
order by grp, kind desc, n desc, label
