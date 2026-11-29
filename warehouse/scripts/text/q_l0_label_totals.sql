-- Text slice L measurement 1, 2026-11-26: per fund, published positions, quarters and distinct labels. Read-only.
select pp.cik, count(*) as positions, count(distinct pp.report_date) as quarters, count(distinct cf.identifier_label) as labels
    , count(*) filter (where cf.identifier_label is null) as no_label
from int_page_position pp join int_context_feature cf using (accession, context_id)
where pp.is_published group by 1 order by 1
