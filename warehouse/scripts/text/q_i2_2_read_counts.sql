-- Slice I task I2 (2): int_industry_read per fund: published positions, industry_source, status, read_by, label and
-- corrected-page checks.
select cik, count(*) as positions
    , count(*) filter (where industry_source = 'heading') as src_heading
    , count(*) filter (where industry_source = 'label') as src_label
    , count(*) filter (where industry_text is null) as no_text
    , count(*) filter (where status = 'not_industry') as st_not_industry
    , count(*) filter (where status = 'no_heading_at_level') as st_no_heading
    , count(*) filter (where status = 'label_not_industry') as st_label_not_industry
    , count(*) filter (where status in ('no_rule', 'several_rules')) as st_no_rule
    , count(*) filter (where read_by = 'corrected_page') as by_corrected_page
    , count(*) filter (where label_check = 'agree') as label_agree
    , count(*) filter (where label_check = 'differ') as label_differ
    , count(*) filter (where corrected_page_check = 'agree') as cpage_agree
    , count(*) filter (where corrected_page_check = 'differ') as cpage_differ
    , count(*) filter (where issuer is null) as no_issuer
from int_industry_read
group by cik order by cik
