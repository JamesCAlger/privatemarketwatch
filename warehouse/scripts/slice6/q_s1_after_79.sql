-- Slice 6: cmp_rate maturity rows whose detail is printed_maturity_production_empty, published: by fund, date and class.
select r.basis, r.cik, r.report_date, c.value as asset_category, r.outcome, r.cause_detail
     , count(*) as n, any_value(left(x.identifier_label, 60) || ' -> ' || coalesce(cast(r.date_new as varchar), cast(r.date_normalised as varchar), '?')) as example
from main.cmp_rate r
join main.int_context_feature x using (accession, context_id)
left join main.int_class_corrected c on c.accession = r.accession and c.context_id = r.context_id and c.field = 'asset_category'
where r.field = 'maturity_date' and r.is_published and r.cause_detail like '%production_empty%'
group by all order by 1, 2, 3
