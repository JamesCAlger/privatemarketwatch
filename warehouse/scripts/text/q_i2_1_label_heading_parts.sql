-- Slice I task I2 (1): label heading parts (int_label_part part heading_text) of published positions, per fund and level,
-- with how many equal the heading at the fund's industry level (int_industry_heading_match, page key).
with pos as (select accession, context_id, cik from int_row_corrected where is_published)
select p.cik, lp.level, count(*) as positions
    , count(*) filter (where m.heading_reading = 'industry') as heading_industry
    , count(*) filter (where lower(regexp_replace(lp.text, '\s', '', 'g')) = m.heading_key) as equal_heading_key
    , count(*) filter (where m.heading_reading <> 'industry') as heading_not_industry
from pos p
join int_label_part lp on lp.accession = p.accession and lp.context_id = p.context_id and lp.part = 'heading_text'
left join int_industry_heading_match m on m.accession = p.accession and m.context_id = p.context_id
group by 1, 2 order by 1, 2
