-- Text slice L task L6 (2026-11-28): the positions of the label_unparsed units of int_text_name_worklist, one row per (accession,
-- context_id) of a published label that no label_split rule reads. The unit key is made here (one definition) and the worklist counts
-- these rows. family: the shape family of the core (macro label_family) for the reason no_fit, empty for the other reasons.
-- core: the label with the decorations int_label took cut out (int_label_read.core), the text a label_split pattern is matched to.
-- has_principal, has_shares, has_spread: whether the filer tagged those terms on the position's context (presence only; no value).
-- decorations: which of row_number, affiliation, marker int_label cut out of the label.
-- Nothing here reads a printed issuer or instrument cell and nothing reads production. No fund name, CIK or format text.
select
    substr(md5(concat_ws('|', 'label_unparsed', o.cik, o.unparsed_reason, coalesce(o.covering_rule_id, ''),
        case when o.unparsed_reason = 'no_fit' then {{ label_family('r.core') }} else '' end)), 1, 16) as unit_key
    , o.accession
    , o.context_id
    , o.cik
    , o.report_date
    , o.unparsed_reason as reason
    , o.covering_rule_id
    , case when o.unparsed_reason = 'no_fit' then {{ label_family('r.core') }} else '' end as family
    , r.core
    , coalesce(f.has_principal, false) as has_principal
    , coalesce(f.has_shares, false) as has_shares
    , coalesce(f.has_spread, false) as has_spread
    , list_filter([
          case when l.row_number is not null then 'row_number' end
          , case when l.affiliation_text is not null then 'affiliation' end
          , case when l.marker_text is not null then 'marker' end], x -> x is not null) as decorations
from {{ ref('int_label_outcome') }} o
join {{ ref('int_label_read') }} r on r.accession = o.accession and r.context_id = o.context_id
join {{ ref('int_label') }} l on l.accession = o.accession and l.context_id = o.context_id
left join {{ ref('int_context_feature') }} f on f.accession = o.accession and f.context_id = o.context_id
where o.outcome = 'unparsed' and o.is_published
