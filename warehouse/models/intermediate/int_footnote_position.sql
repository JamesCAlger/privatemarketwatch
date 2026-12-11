-- The published positions the footnote models read, with their printed row (text slice F, 2026-12-10). One row per published
-- position: (accession, context_id).
-- Two kinds, by origin:
--   read        a position published as read (int_page_position.is_published), placed by its fair-value fact; its issuer
--               row from int_page_name_cell
--   correction  a position a correction made published that the read has no row for (int_name_corrected_page_cell: no
--               fair-value fact, the page prints a dash), placed by its other facts
-- Found on 2026-12-10 when 13 positions production flags non-accrual had no row in the footnote models: they are of the
-- second kind. Every footnote model reads its positions from here, so the two kinds are treated alike.
-- placement_status one_row: row_index and table_index are the printed row; otherwise both are null and the position has no
-- marker route. issuer_origin, issuer_row, name_rule_id: as the page name read gives them (the row the issuer was carried from).
select
    p.accession, p.context_id, p.cik, p.report_date, 'read' as origin
    , p.placement_status, p.row_index, p.table_index
    , n.issuer_origin, n.issuer_row, n.rule_id as name_rule_id
from {{ ref('int_page_position') }} p
left join {{ ref('int_page_name_cell') }} n on n.accession = p.accession and n.context_id = p.context_id
where p.is_published
union all
select
    c.accession, c.context_id, c.cik, c.report_date, 'correction'
    , c.placement_status, c.row_index, c.table_index
    , c.issuer_origin, c.issuer_row, c.rule_id
from {{ ref('int_name_corrected_page_cell') }} c
