-- C9 fix round 1 (review I4): published PIK-only rows with the reading withheld (interest_rate unresolved, reason text_not_read, a corrected
-- PIK rate above zero) that no C9 rule reaches (no R2 or R3 candidate), one line each (written to docs/c9_not_reached.csv by
-- scripts/text/l8_export_list.py), with the reason, the fund's latest quarter flag, the printed reference rate, PIK rate and fair value.
with pos as (select accession, context_id, cik, report_date from int_row_corrected where is_published),
latest as (select cik, max(report_date) as latest from pos group by cik),
w as (
  select f.accession, f.context_id from int_field_corrected f
  where f.field = 'interest_rate' and f.status = 'unresolved' and f.reason = 'text_not_read'
),
v as (select accession, context_id, any_value(value) filter (where field = 'pik_rate') as pik_rate
        , any_value(value) filter (where field = 'fair_value') as fair_value
      from int_field_corrected where field in ('pik_rate', 'fair_value') group by all),
k as (select distinct accession, context_id from int_class_value_candidate where rule similar to 'R[23].*'),
fam as (select p.accession, p.context_id, p.category, c.family, p.category_rule_id from int_class_position p join class_category c on c.value = p.category),
rd as (select cik, action, valid_from, valid_to from stg_reading_rule where action in ('pik_only_is_coupon', 'pik_only_is_margin'))
select d.fund_name as fund, p.cik, p.report_date as quarter, p.report_date = l.latest as is_latest_quarter
    , iss.value as issuer, it.value as instrument_text, coalesce(rt.source || ': ' || rt.text_printed, '') as printed_class_text
    , fam.category, fam.family, t.reference_rate as printed_reference_rate, v.pik_rate, v.fair_value
    , case
        when fam.family is null then 'no category'
        when t.reference_rate is not null and not exists (select 1 from rd where rd.cik = p.cik and rd.action = 'pik_only_is_margin'
                 and (rd.valid_from is null or rd.valid_from <= p.report_date) and (rd.valid_to is null or rd.valid_to >= p.report_date))
            then 'printed reference rate, and the fund declares no margin reading (only the coupon reading)'
        when t.reference_rate is not null and fam.family <> 'debt'
            then 'printed reference rate on a non-debt position: the margin reading (R2b) is for debt only, and R3 takes only a coupon (no reference rate)'
        else 'other'
      end as reason
    , p.accession || '|' || p.context_id as key
from w
join pos p on p.accession = w.accession and p.context_id = w.context_id
join latest l on l.cik = p.cik
left join v on v.accession = w.accession and v.context_id = w.context_id
left join fam on fam.accession = w.accession and fam.context_id = w.context_id
left join int_class_text_rule rt on rt.rule_id = fam.category_rule_id
left join int_text_rate_read t on t.accession = w.accession and t.context_id = w.context_id
left join int_name_corrected iss on iss.accession = w.accession and iss.context_id = w.context_id and iss.field = 'issuer'
left join int_name_corrected it on it.accession = w.accession and it.context_id = w.context_id and it.field = 'instrument_text'
left join dim_fund d on d.cik = p.cik
where coalesce(v.pik_rate, 0) > 0
  and not exists (select 1 from k where k.accession = w.accession and k.context_id = w.context_id)
order by p.cik, p.report_date desc, issuer
