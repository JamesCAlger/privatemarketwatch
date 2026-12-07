-- Text slice I task I2 (controller ruling 2026-12-07, condition 2): industry_text holds only what the page or the label prints,
-- never a production or filled value. Recomputed here from the read models alone (int_industry_heading_match,
-- int_industry_corrected_page, int_label_part), not from int_industry_read's own columns. Ceiling 0, error. One row per problem:
--   text not the heading read  industry_source heading and industry_text differs from the industry_text of the read named by
--                              read_by (page: int_industry_heading_match; corrected_page: int_industry_corrected_page)
--   text not the label read    industry_source label and industry_text differs from the label's heading part at the rule's
--                              level (macro industry_text), or the heading read has a heading at the level
--   text without a source      industry_text with no industry_source, or a source with no text
--   printed fill differs       industry_fill_source printed and industry_filled differs from industry_text, or industry_text
--                              has a value and the fill source is not printed
with r as (
    select * from {{ ref('int_industry_read') }}
)

, label as (
    select l.accession, l.context_id, l.level, {{ industry_text('l.text') }} as label_text
    from {{ ref('int_label_part') }} l
    where l.part = 'heading_text'
)

select r.accession, r.context_id, 'text not the heading read' as problem
from r
left join {{ ref('int_industry_heading_match') }} m on m.accession = r.accession and m.context_id = r.context_id
left join {{ ref('int_industry_corrected_page') }} c on c.accession = r.accession and c.context_id = r.context_id
where r.industry_source = 'heading'
  and r.industry_text is distinct from case r.read_by when 'page' then m.industry_text when 'corrected_page' then c.industry_text end
union all
select r.accession, r.context_id, 'text not the label read'
from r
left join {{ ref('int_industry_heading_match') }} m on m.accession = r.accession and m.context_id = r.context_id
left join label l on l.accession = r.accession and l.context_id = r.context_id and l.level = m.heading_level
where r.industry_source = 'label'
  and (r.industry_text is distinct from l.label_text or m.heading_text_printed is not null)
union all
select accession, context_id, 'text without a source'
from r
where (industry_text is null) <> (industry_source is null)
union all
select accession, context_id, 'printed fill differs'
from r
where (industry_fill_source = 'printed' and industry_filled is distinct from industry_text)
   or (industry_text is not null and industry_fill_source is distinct from 'printed')
