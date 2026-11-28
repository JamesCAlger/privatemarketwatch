-- Text slice L task L4, hard constraint N3: a carried issuer comes from a row that (a) is above the position's row, (b) is in
-- the same schedule, (c) has tagged facts (stg_filed_document_row.fact_count > 0, read from the filed layer, not from the
-- model's own cell table), and (d) exists (the row named by issuer_row). Also: an own issuer is read from the position's own
-- row. A heading row (no facts) never gives an issuer: problem (c). Severity warn (controller ruling 4: the constraints N1 to N3
-- do not block in this slice). Ceiling 0 after the four positions carried from a heading in the first measurement (listed in
-- q_l4_carry_heading.sql), which are refused, not carried: measured 0. Fix round 1 adds the total-row check (problem 5).
{{ config(severity='warn') }}
select n.accession, n.context_id, 'carried row not above' as problem
from {{ ref('int_page_name_cell') }} n
where n.issuer_origin = 'carried' and n.issuer_row >= n.row_index
union all
select n.accession, n.context_id, 'carried row in another schedule'
from {{ ref('int_page_name_cell') }} n
join {{ ref('stg_filed_document_row') }} d on d.accession = n.accession and d.row_index = n.issuer_row
join {{ ref('int_page_schedule') }} s on s.accession = d.accession and s.table_index = d.table_index
where n.issuer_origin = 'carried' and s.schedule_seq <> n.schedule_seq
union all
select n.accession, n.context_id, 'carried row has no tagged facts (a heading)'
from {{ ref('int_page_name_cell') }} n
join {{ ref('stg_filed_document_row') }} d on d.accession = n.accession and d.row_index = n.issuer_row
where n.issuer_origin = 'carried' and coalesce(d.fact_count, 0) = 0
union all
select n.accession, n.context_id, 'carried row not found'
from {{ ref('int_page_name_cell') }} n
anti join {{ ref('stg_filed_document_row') }} d on d.accession = n.accession and d.row_index = n.issuer_row
where n.issuer_origin = 'carried'
union all
select n.accession, n.context_id, 'own issuer not from the position row'
from {{ ref('int_page_name_cell') }} n
where n.issuer_origin = 'own' and n.issuer_row <> n.row_index
union all
-- fix round 1 (item 7): a carried issuer whose text starts with Total or Subtotal is a total row that has facts. Measured 0 in
-- q_l4f_carry_total.sql (12,463 and 3,327 carried in the two funds that carry; the 9 texts that hold the word "Total" inside a name, such as
-- "Total Power Limited", do not start with it); a rise needs a rule that refuses the carry from such a row, stated as data.
select n.accession, n.context_id, 'carried issuer is a total row'
from {{ ref('int_page_name_cell') }} n
where n.issuer_origin = 'carried' and regexp_matches(n.issuer_text, '(?i)^\s*(sub-?)?total\b')
