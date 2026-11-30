-- T4: superseded_section_heading held rows left after T4 (int_text_class_held), per fund, filing and held value, with
-- the position's heading path (int_position_heading, level:text) of one example. Read-only. Run from warehouse/.
with s as (
    select h.cik, h.accession, h.report_date, h.context_id, h.held_value
    from int_text_class_held h where h.constraint_name = 'superseded_section_heading'
)
select s.cik, s.report_date, s.held_value, count(*) as rows_, min(s.context_id) as example
    , (select string_agg(p.heading_level || ':' || p.text, ' / ' order by p.heading_level desc)
       from int_position_heading p where p.accession = min(s.accession) and p.context_id = min(s.context_id)) as path
from s group by s.cik, s.report_date, s.held_value order by 1, 2
