-- Text slice C task C4 fix round 1 (controller ruling 22): positions published only after corrections (int_class_corrected_page, read_by
-- corrected_page) that belong to a filing whose headings (int_page_heading, keyed by norm_text, the key class_text heading rules use)
-- carry a class_text heading rule that states a category or a lien, in force at the report date. One row per such position, with the
-- class-stating heading texts of the filing. These positions are read without headings (int_position_heading covers the read's
-- positions only); a row here is a position whose missing headings could matter. Test int_class_corrected_page_heading_rules (warn
-- above 0; measured 0 on 2026-11-29). A listing, never a value. Sits on the corrected side.
with corrected as (
    select distinct accession, context_id, cik, report_date
    from {{ ref('int_class_corrected_page') }}
    where read_by = 'corrected_page'
)

select c.cik, c.accession, c.context_id, c.report_date
    , string_agg(distinct r.text_printed, '; ' order by r.text_printed) as class_headings_in_filing
from corrected c
join {{ ref('int_page_heading') }} h on h.accession = c.accession
join {{ ref('int_class_text_rule') }} r
    on r.cik = c.cik and r.source = 'heading' and r.text_key = h.norm_text
    and (r.category is not null or r.lien is not null)
    and {{ class_text_rule_in_force('r', 'c.report_date') }}
group by c.cik, c.accession, c.context_id, c.report_date
