-- Footnote statuses slice (2026-12-17, owner ruling): one row per published position whose OWN printed row carries the marker of a
-- footnote that says nothing was drawn (status undrawn of the fund's footnote_status rule): (accession, context_id).
-- Page layer only: positions as read (int_page_position), never corrected ones, so the text checks may read it
-- (pytests/test_text_models_no_production.py). int_position_status gives the same status after corrections, for publishing.
-- A marker anywhere in a text cell counts, in the middle of it too (the same reading as int_footnote_mark, macro footnote_cell_mark).
-- A marker carried from the issuer's row is NOT used. Not evidence on its own: the checks also need a fair value not above zero.
with mark as (
    {{ footnote_cell_mark(ref('int_page_cell_column')) }}
)

, mark_label as (
    select m.accession, m.row_index, cast(u.label as integer) as label
    from mark m, unnest(m.labels) as u (label)
)

, undrawn_note as (
    select distinct f.accession, f.list_seq, f.label, r.rule_id, r.cik, r.valid_from, r.valid_to
    from {{ ref('int_footnote_printed') }} f
    join {{ ref('int_footnote_rule') }} r on r.family_key = f.family_key
    where list_contains(r.statuses, 'undrawn')
)

select p.accession, p.context_id, min(n.rule_id) as rule_id
from {{ ref('int_page_position') }} p
join mark_label m on m.accession = p.accession and m.row_index = p.row_index
join {{ ref('int_footnote_table_list') }} l on l.accession = p.accession and l.table_index = p.table_index
join undrawn_note n on n.accession = p.accession and n.list_seq = l.list_seq and n.label = m.label and n.cik = p.cik
where p.is_published and p.placement_status = 'one_row'
  and p.report_date >= n.valid_from and (n.valid_to is null or p.report_date <= n.valid_to)
group by p.accession, p.context_id
