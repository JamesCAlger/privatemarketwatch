-- Text slice L task L3 (2026-11-27): what became of each label. One row per (accession, context_id) of int_label.
--
-- outcome   split       the issuer and at least one other content part (instrument_text, heading_text, rate_text or
--                       maturity_text). The row number, the affiliation text and the marker are decorations: a label
--                       with an issuer and decorations only is issuer_only.
--           issuer_only the label is read as an issuer alone: the global default rule, or a fund rule whose label has
--                       no instrument (a format whose instrument is optional and absent).
--           unparsed    the label could not be read by the rule that covers its date. unparsed_reason says why:
--                       no_fit        a fund rule covers the label's date and the core fits none of its patterns;
--                       ambiguous     two covering rules fit;
--                       head_not_cut  the rule names a part head and the head does not start with the printed heading;
--                       head_brand_not_found  a brand heading is printed and the label does not repeat it after the industry;
--                       part_spans_decoration  a part of the rule's cut had a decoration cut out of its middle;
--                       empty_core    nothing is left of the label after the decorations are cut out.
--                       It still gets the whole label as its one issuer part, through the default rule, graded untested.
-- rule_id, grade   the rule that read the label (the default's, and grade untested, for an unparsed label); covering_rule_id the fund rule
--                  that covers the date (any, the smallest id), null where none does.
-- is_published     the label's context has a printed, published position row (int_page_position): the scope of the
--                  ceilings on unparsed.
-- Agreement with the page is consistency, not correctness. No page was read by a person.
with content as (
    select p.accession, p.context_id
        , bool_or(p.part in ('instrument_text', 'heading_text', 'rate_text', 'maturity_text')) as has_content
        , bool_or(p.part = 'issuer' and p.rule_id = d.rule_id) as default_issuer
    from {{ ref('int_label_part') }} p
    cross join {{ ref('label_split_default') }} d
    group by 1, 2
)

select
    h.accession
    , h.context_id
    , h.cik
    , h.report_date
    , case
        when fb.unparsed then 'unparsed'
        when coalesce(c.has_content, false) then 'split'
        else 'issuer_only'
      end as outcome
    , case when h.status = 'unparsed' then h.unparsed_reason when fb.unparsed then 'part_spans_decoration' end
        as unparsed_reason
    , case when fb.unparsed and h.status = 'fund' then d.rule_id else h.rule_id end as rule_id
    , case when fb.unparsed then 'untested' else h.grade end as grade
    , h.covering_rule_id
    , exists (
        select 1 from {{ ref('int_page_position') }} pp
        where pp.accession = h.accession and pp.context_id = h.context_id and pp.is_published
      ) as is_published
from {{ ref('int_label_read') }} h
cross join {{ ref('label_split_default') }} d
left join content c on c.accession = h.accession and c.context_id = h.context_id
cross join lateral (select h.status = 'unparsed' or (h.status = 'fund' and coalesce(c.default_issuer, false)) as unparsed) fb
