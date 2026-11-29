-- Text slice L task L5: five examples per fund of an issuer disagreement of kind different (smallest keys). Read-only.
select right(cik, 4) as fund, report_date, context_id, substr(page_value, 1, 60) as page_value, substr(value, 1, 60) as label_value
from (select h.*, row_number() over (partition by cik order by accession, context_id) as rn
      from int_text_name_held h where part = 'issuer' and difference_kind = 'different')
where rn <= 5 order by 1, rn
