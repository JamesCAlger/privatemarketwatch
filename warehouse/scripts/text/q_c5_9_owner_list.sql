-- C5 owner list docs/c5_class_freshness.csv (scripts/text/l8_export_list.py): unique-key rows only (one valued position under the key in both
-- quarters), prefix_only text rows left out (counted in the baseline), sorted by fund, kind and quarter. A drift between two texts the same filer typed in consecutive quarters: neither is shown
-- stale by it, and the same text is not shown to be the same position.
select f.fund_name as fund, x.report_date as quarter, x.previous_report_date as previous_quarter
    , case x.kind
        when 'page_class_changed_label_same' then 'Printed page class changed, label text the same'
        when 'label_class_changed_page_same' then 'Label class changed, printed issuer and instrument the same'
        when 'page_text_changed_label_same' then 'Printed instrument text changed, label text the same'
        when 'label_text_changed_page_same' then 'Label instrument text changed, printed issuer and instrument the same'
      end as what_changed
    , x.field, x.key_text as key_text, x.values_before as before, x.values_after as after
from int_text_class_freshness x
left join dim_fund f on f.cik = x.cik
where x.key_is_unique and coalesce(x.difference_kind, 'other') <> 'prefix_only'
order by f.fund_name, x.kind, x.report_date, x.key_text, x.field
