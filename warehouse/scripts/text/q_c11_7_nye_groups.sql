-- C11: not_yet_explained and old_wrong grouped by fund, field, the two values and this layer's own fields, with one example each
select cause, cik, field, value_here, value_production, category, category_status, category_source, lien, lien_source, instrument_type,
    issuer_kind_from, any_value(category_text) category_text, count(*) n, min(accession || ' ' || context_id) example
from cmp_class
where cause in ('not_yet_explained', 'old_wrong')
group by all
order by cause, cik, field, n desc
