-- C0 section 2: per fund, published positions after corrections, how many have a printed row (int_page_position one_row), how many have a heading at level 0, 1, 2 (int_position_heading), and how many have none. Positions with no heading row are not in any heading table of section 2.
with p as (select cik, accession, context_id from int_row_corrected where is_published),
pp as (select accession, context_id from int_page_position where placement_status = 'one_row'),
h as (select accession, context_id, count(*) n_levels, bool_or(heading_level = 0) l0, bool_or(heading_level = 1) l1, bool_or(heading_level = 2) l2, bool_or(heading_level = 3) l3 from int_position_heading group by all)
select p.cik, count(*) positions, count(pp.accession) with_printed_row, count(h.accession) with_any_heading, count(*) - count(h.accession) with_no_heading,
       count(*) filter (where h.l0) level0, count(*) filter (where h.l1) level1, count(*) filter (where h.l2) level2, count(*) filter (where h.l3) level3,
       count(*) filter (where pp.accession is null) without_printed_row
from p left join pp using (accession, context_id) left join h using (accession, context_id) group by p.cik order by p.cik
