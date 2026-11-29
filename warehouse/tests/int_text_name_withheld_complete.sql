-- Text slice L task L5 fix round 1 (controller ruling 19): a label instrument is withheld exactly where the page rule has no instrument column.
-- Ceiling 0 for each:
--   published anyway      a withheld position that also has an instrument row in int_text_name_read (the label value reached the field)
--   rule has a column     a withheld position whose page rule has an instrument column
--   no page rule          a withheld position with no page rule (the label fallback applies there)
--   not withheld          a published position whose page rule has no instrument column and whose instrument is label-sourced
--   keyed twice           two withheld rows for one position
select w.accession, w.context_id, 'published anyway' as problem
from {{ ref('int_text_name_withheld') }} w
join {{ ref('int_text_name_read') }} r
    on r.accession = w.accession and r.context_id = w.context_id and r.part = 'instrument_text'
union all
select w.accession, w.context_id, 'rule has a column'
from {{ ref('int_text_name_withheld') }} w
join {{ ref('int_page_name_rule') }} p on p.rule_id = w.page_rule_id
where p.instrument_column is not null
union all
select w.accession, w.context_id, 'no page rule'
from {{ ref('int_text_name_withheld') }} w where w.page_rule_id is null
union all
select r.accession, r.context_id, 'not withheld'
from {{ ref('int_text_name_read') }} r
join {{ ref('int_page_name_cell') }} c on c.accession = r.accession and c.context_id = r.context_id
join {{ ref('int_page_name_rule') }} p on p.rule_id = c.rule_id
where r.part = 'instrument_text' and r.source = 'label' and p.instrument_column is null
union all
select accession, context_id, 'keyed twice'
from {{ ref('int_text_name_withheld') }} group by 1, 2 having count(*) > 1
