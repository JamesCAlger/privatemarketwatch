-- Text slice L task L3 fix round 3: the head cut's known wrong issuers, listed by accession and context. A published position whose
-- label was cut at a level 0 (brand) heading (a heading_text level 0 part) although the brand begins the legal name: the printed issuer
-- cell is the brand and the label's issuer part put together ("Relativity" + "ODA LLC" = "Relativity ODA LLC"). This is the opposite
-- failure of the rule's not_a_name list: what is left holds a word the list does not know ("ODA", "Finco", "Parent"), so the cut is
-- made. They are listed here, not hidden: ceiling baseline_max.int_label_head_cut_over_cut = 6 (measured 2026-11-28: ODA LLC 4, Finco
-- Germany GmbH 1, Parent Company LLC 1; scripts/text/q_l3f3_over_cut.sql). No stated rule tells them from a brand followed by a
-- distinct company name ("Verscend" then "Cotiviti, Inc.") without reading the page, which the label side must not do; the page
-- is read here only to count, in a test, never by a model. A rise is a new brand that begins its legal name with an unlisted word.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_label_head_cut_over_cut']) }}
select o.accession, o.context_id, o.cik, o.report_date
    , h.text as brand_heading_cut_off, i.text as label_issuer, c.issuer_text as printed_issuer
from {{ ref('int_label_outcome') }} o
join {{ ref('int_label_part') }} h
    on h.accession = o.accession and h.context_id = o.context_id and h.part = 'heading_text' and h.level = 0
join {{ ref('int_label_part') }} i
    on i.accession = o.accession and i.context_id = o.context_id and i.part = 'issuer'
join {{ ref('int_page_name_cell') }} c on c.accession = o.accession and c.context_id = o.context_id
where o.is_published
  and lower(replace(c.issuer_text, ' ', '')) = lower(replace(h.text || i.text, ' ', ''))
