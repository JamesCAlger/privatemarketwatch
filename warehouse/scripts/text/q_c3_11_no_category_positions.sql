-- C3 fix round 1 (ruling 14, review I2): published positions that get no category from any text: no instrument-text rule with a
-- category in force and no heading rule with a category in force on any heading above them (a conditional instrument rule counts
-- as giving no category: none of them states one). Per position: fund, accession, context, quarter, the cash flag of the row
-- (int_row_corrected.is_cash), fair value after corrections, and the heading texts attached. These are task C4's starting set of
-- positions whose category must come from somewhere other than a text. The heading key is a copy of macro page_heading_key.
with pos as (select cik, accession, context_id, report_date, is_cash from int_row_corrected where is_published),
r as (select * from int_class_text_rule where category is not null),
txt as (
    select p.cik, p.accession, p.context_id, p.report_date, 'instrument_text' as source, lower(n.value) as text_key
    from pos p join int_name_corrected n on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'instrument_text' and n.is_published and n.value is not null and trim(n.value) <> ''
    union
    select p.cik, p.accession, p.context_id, p.report_date, 'heading',
           regexp_replace(regexp_replace(regexp_replace(lower(coalesce(h.text, '')), '\(?\s*continued\s*\)?', '', 'g'),
                          '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g')
    from pos p join int_position_heading h on h.accession = p.accession and h.context_id = p.context_id
),
with_cat as (
    select distinct t.accession, t.context_id
    from txt t join r on r.cik = t.cik and r.source = t.source and r.text_key = t.text_key
        and (r.valid_from is null or t.report_date >= r.valid_from) and (r.valid_to is null or t.report_date <= r.valid_to)
),
hd as (select accession, context_id, string_agg(text, ' > ' order by heading_level) as headings from int_position_heading group by all),
fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value')
select p.cik, p.accession, p.context_id, p.report_date, p.is_cash, fv.fair_value, hd.headings
from pos p
left join with_cat w on w.accession = p.accession and w.context_id = p.context_id
left join hd on hd.accession = p.accession and hd.context_id = p.context_id
left join fv on fv.accession = p.accession and fv.context_id = p.context_id
where w.accession is null
order by p.cik, p.report_date, p.accession, p.context_id
