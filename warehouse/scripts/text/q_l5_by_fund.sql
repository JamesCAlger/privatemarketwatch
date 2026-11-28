-- Text slice L task L5: published positions, per fund and part, over all quarters: source, status, kinds, grades. Read-only.
select right(cik, 4) as fund, part, count(*) as n
    , count(*) filter (where source = 'page') as src_page, count(*) filter (where source = 'label') as src_label
    , count(*) filter (where status = 'agree') as agree, count(*) filter (where status = 'differ') as differ
    , count(*) filter (where status = 'page_only') as page_only, count(*) filter (where status = 'label_only') as label_only
    , count(*) filter (where difference_kind = 'case_only') as case_only
    , count(*) filter (where difference_kind = 'punctuation_only') as punct
    , count(*) filter (where difference_kind = 'label_longer') as label_longer
    , count(*) filter (where difference_kind = 'page_longer') as page_longer
    , count(*) filter (where difference_kind = 'different') as different
    , count(*) filter (where grade = 'checked') as g_checked, count(*) filter (where grade = 'untested') as g_untested
    , count(*) filter (where grade not in ('checked', 'untested')) as g_other
from int_text_name_read where is_published and part in ('issuer', 'instrument_text')
group by 1, 2 order by 2, 1
