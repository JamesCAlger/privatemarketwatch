-- Text slice C task C4 (2026-11-29; fix round 1): the class read after corrections, for two sets of positions the read side cannot
-- read right (the pattern and reasons of task L11 part B). One row per (accession, context_id, field), with the columns of
-- int_text_class_read (macro class_text_read: the same definition, not a copy) and read_by:
--   corrected_page  positions a correction made published that the read has no row for (int_name_corrected_page_cell: 60 on
--                   2026-11-29). cell: the instrument text of their printed row (or the corrected text, where a name correction
--                   changed it). heading: NONE: int_position_heading has positions of int_page_position only. Controller ruling 22:
--                   they stay read without headings; measured with int_position_heading's own rule, no heading above any of the 60
--                   states a class or an issuer kind (0 of 60 would change). Test int_class_corrected_page_heading_rules warns the
--                   first time such a position belongs to a filing whose headings carry a class rule that states a category or lien.
--   corrected_text  positions of the read side whose instrument text a name correction changed (int_name_corrected, field
--                   instrument_text, a correction whose value differs from the baseline; fix round 1, review M6). cell: the
--                   corrected text; heading: int_position_heading (the same headings the read uses).
-- label: the label's instrument part (int_label_part); cash: int_row_corrected.is_cash.
-- This model sits AFTER the corrections (it reads int_row_corrected and int_name_corrected); the read has no path to it. Held values of
-- these positions stay in the held column; int_text_class_held and int_text_class_finding are the read side's. Agreement is
-- consistency, not correctness.
with name_corrected as (
    select accession, context_id, value
    from {{ ref('int_name_corrected') }}
    where field = 'instrument_text' and is_published and correction_id is not null and value is distinct from value_before
)

, target as (
    select c.accession, c.context_id, 'corrected_page' as read_by
    from {{ ref('int_name_corrected_page_cell') }} c
    union
    select n.accession, n.context_id, 'corrected_text'
    from name_corrected n
    anti join {{ ref('int_name_corrected_page_cell') }} c on c.accession = n.accession and c.context_id = n.context_id
)

, pos as (
    select t.accession, t.context_id, r.cik, r.report_date, r.is_published, r.is_cash
    from target t
    join {{ ref('int_row_corrected') }} r on r.accession = t.accession and r.context_id = t.context_id
    where r.is_published
)

, cell as (
    select t.accession, t.context_id, case when n.context_id is not null then n.value else c.instrument_text end as text
    from target t
    left join name_corrected n on n.accession = t.accession and n.context_id = t.context_id
    left join {{ ref('int_name_corrected_page_cell') }} c on c.accession = t.accession and c.context_id = t.context_id
)

, heading as (
    select h.accession, h.context_id, h.heading_rank, h.distance_rows, h.text
    from {{ ref('int_position_heading') }} h
    join target t on t.accession = h.accession and t.context_id = h.context_id
)

, label as (
    select accession, context_id, text from {{ ref('int_label_part') }} where part = 'instrument_text'
)

, class_read as (
    select * from {{ class_text_read('pos', 'cell', 'heading', 'label') }}
)

select r.*, t.read_by
from class_read r
join target t on t.accession = r.accession and t.context_id = r.context_id
