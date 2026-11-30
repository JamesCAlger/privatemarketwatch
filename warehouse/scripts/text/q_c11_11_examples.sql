-- C11: one real example per cause (the most frequent fund and field of the cause, smallest accession and context there): this layer's value,
-- production's, the printed text of the deciding read field (heading or cell, from the vocabulary line), and the cell's text where the
-- category's cell rule differs from the deciding rule.
with g as (
    select cause, cik, field, count(*) n, row_number() over (partition by cause order by count(*) desc, cik, field) rk
    from cmp_class where cause is not null group by 1, 2, 3
)
, ex as (
    select c.*, row_number() over (partition by c.cause order by c.accession, c.context_id) rn
    from cmp_class c join g on g.cause = c.cause and g.cik = c.cik and g.field = c.field and g.rk = 1
)
select ex.cause, ex.cik, ex.field, ex.report_date, ex.accession, ex.context_id, ex.value_here, ex.value_production, ex.category,
    ex.category_status, ex.lien, ex.lien_source, ex.instrument_type, ex.issuer_kind_from, ex.deciding_text, cr.text_printed as cell_text,
    ex.production_exposure_type, ex.tests_matched
from ex
left join int_text_class_read r on r.accession = ex.accession and r.context_id = ex.context_id and r.field = 'category'
left join int_class_text_rule cr on cr.rule_id = r.cell_rule_id
where ex.rn = 1
order by ex.cause
