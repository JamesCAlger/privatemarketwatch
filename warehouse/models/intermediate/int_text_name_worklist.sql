-- Text slice L task L6 (2026-11-28): the residue of the name read, one row per UNIT. A unit is what one proposal (or one listing) is about.
-- The residue is what no stated rule reads. Nothing here decides a value; nothing reads this model but the bundle, the verdict and the
-- scripts. Slice R's equivalent is int_text_worklist (rate columns); this is the same step for issuer and instrument names.
--
-- unit_key     first 16 hex characters of md5(unit_kind | cik | key_a | key_b | family): a function of the sorted keys only, so it is the
--              same on every build (tests/int_text_name_worklist_keys.sql).
-- unit_kind    label_unparsed       a published label that no label_split rule reads (int_label_outcome.outcome unparsed). key_a the
--                                   unparsed reason, key_b the covering rule (the smallest id), family the shape family (macro
--                                   label_family) for the reason no_fit and empty otherwise.
--              cut_refused          a published position whose page cell holds the rule's separator but the cut was refused
--                                   (int_page_name_cell.cut_refusal, the text after the separator held in cell_instrument_tail). key_a the
--                                   refusal, key_b the page rule.
--              instrument_differs   a published position of a page rule that cuts, where the page's instrument and the label's differ
--                                   (int_text_name_read, status differ). key_a the kind of difference, key_b the page rule.
--              head_over_cut        a label whose brand heading was cut off although the brand begins the legal name (the six of
--                                   tests/baseline_int_label_head_cut_over_cut.sql). key_a over_cut.
--              known_wrong_case     a case a rule records as known wrong (head_cut cases with known_wrong true). key_a the rule's format.
--                                   rows_in_unit counts cases, not positions.
--              table_no_label_source  a table signature with published positions and no label_source rule (issuer_reason no_rule). key_a the
--                                   table signature. Measured 0 on 2026-11-28; the test int_text_name_worklist_no_table_without_source
--                                   fails above 0, because a bundle for this kind is NOT built (see why_not).
-- proposable   a rule proposal can change the outcome. proposal_kind label_split for label_unparsed with reason no_fit; null otherwise.
-- why_not      the reason a unit is a listing and not a proposal (null for a proposable unit). Closed list of texts, one per kind or reason.
-- rows_in_unit positions (label_unparsed, cut_refused, instrument_differs, head_over_cut, table_no_label_source) or cases (known_wrong_case).
-- distinct_texts  distinct label cores (label_unparsed, head_over_cut), distinct printed cells (cut_refused), distinct page instruments
--              (instrument_differs), 1 per case, or 0.
-- quarters     the report dates of the unit, 'YYYY-MM-DD' joined by ',' (null for known_wrong_case).
-- NOT on the worklist (owner 2026-11-27): a label that differs from the page in name for the ISSUER. That is a finding (int_text_name_finding),
-- not agent work. instrument_differs is listed only because the plan names it; every row of it is such a finding as well.
-- No fund name, no CIK and no format text is written here. Agreement with the page is consistency, not correctness; no page was read by a person.
with u_label as (
    select unit_kind, cik, key_a, key_b, family, rows_in_unit, distinct_texts, first_report_date, last_report_date, quarters
        , proposable, proposal_kind, why_not
    from {{ ref('int_text_name_unit_label') }}
)

, u_refused as (
    select 'cut_refused' as unit_kind, cik, cut_refusal as key_a, coalesce(rule_id, '') as key_b, '' as family
        , count(*) as rows_in_unit, count(distinct issuer_text || '|' || coalesce(cell_instrument_tail, '')) as distinct_texts
        , min(report_date) as first_report_date, max(report_date) as last_report_date
        , string_agg(distinct cast(report_date as varchar), ',' order by cast(report_date as varchar)) as quarters
        , false as proposable, cast(null as varchar) as proposal_kind
        , 'the cut object has a separator, an occurrence, instrument words and a tail pattern; none of them tells these cells from a company name or a bracketed instrument without naming it' as why_not
    from {{ ref('int_page_name_cell') }}
    where cut_refusal is not null
    group by 1, 2, 3, 4, 5
)

, u_differs as (
    select 'instrument_differs' as unit_kind, c.cik, r.difference_kind as key_a, coalesce(c.rule_id, '') as key_b, '' as family
        , count(*) as rows_in_unit, count(distinct r.value) as distinct_texts
        , min(r.report_date) as first_report_date, max(r.report_date) as last_report_date
        , string_agg(distinct cast(r.report_date as varchar), ',' order by cast(r.report_date as varchar)) as quarters
        , false as proposable, cast(null as varchar) as proposal_kind
        , 'the page and the label name the instrument differently: a finding about the two texts, not a rule' as why_not
    from {{ ref('int_text_name_read') }} r
    join {{ ref('int_page_name_cell') }} c on c.accession = r.accession and c.context_id = r.context_id
    join {{ ref('int_page_name_rule') }} pr on pr.rule_id = c.rule_id and pr.cut_separator is not null
    where r.part = 'instrument_text' and r.status = 'differ' and r.is_published
    group by 1, 2, 3, 4, 5
)

, u_over as (
    select 'head_over_cut' as unit_kind, o.cik, 'over_cut' as key_a, '' as key_b, '' as family
        , count(*) as rows_in_unit, count(distinct i.text) as distinct_texts
        , min(o.report_date) as first_report_date, max(o.report_date) as last_report_date
        , string_agg(distinct cast(o.report_date as varchar), ',' order by cast(o.report_date as varchar)) as quarters
        , false as proposable, cast(null as varchar) as proposal_kind
        , 'no stated rule tells these from a brand followed by a distinct company name without reading the printed issuer, which the label side must not do' as why_not
    from {{ ref('int_label_outcome') }} o
    join {{ ref('int_label_part') }} h
        on h.accession = o.accession and h.context_id = o.context_id and h.part = 'heading_text' and h.level = 0
    join {{ ref('int_label_part') }} i on i.accession = o.accession and i.context_id = o.context_id and i.part = 'issuer'
    join {{ ref('int_page_name_cell') }} c on c.accession = o.accession and c.context_id = o.context_id
    where o.is_published
      and lower(replace(c.issuer_text, ' ', '')) = lower(replace(h.text || i.text, ' ', ''))
    group by 1, 2, 3, 4, 5
)

, u_known as (
    select 'known_wrong_case' as unit_kind, cik, json_extract_string(parameter, '$.format') as key_a, rule_id as key_b, '' as family
        , count(*) as rows_in_unit, count(*) as distinct_texts
        , cast(null as date) as first_report_date, cast(null as date) as last_report_date, cast(null as varchar) as quarters
        , false as proposable, cast(null as varchar) as proposal_kind
        , 'a recorded failure of a stated heuristic: the rule is the thing to change, with the owner' as why_not
    from (
        select cik, rule_id, parameter
            , unnest(coalesce(from_json(json_extract(parameter, '$.head_cut.cases'), '["JSON"]'), []::JSON[])) as hc
        from {{ ref('stg_reading_rule') }}
        where action = 'label_split'
    )
    where coalesce(json_extract_string(hc, '$.known_wrong'), 'false') = 'true'
    group by 1, 2, 3, 4, 5
)

, u_table as (
    select 'table_no_label_source' as unit_kind, cik, coalesce(table_signature, '') as key_a, '' as key_b, '' as family
        , count(*) as rows_in_unit, 0 as distinct_texts
        , min(report_date) as first_report_date, max(report_date) as last_report_date
        , string_agg(distinct cast(report_date as varchar), ',' order by cast(report_date as varchar)) as quarters
        , false as proposable, 'label_source' as proposal_kind
        , 'a label_source proposal is not built yet: this kind was measured at 0 units when the run was prepared, and the test fails when it is above 0' as why_not
    from {{ ref('int_page_name_cell') }}
    where issuer_reason = 'no_rule' and table_signature is not null
    group by 1, 2, 3, 4, 5
)

, every_unit as (
    select * from u_label
    union all select * from u_refused
    union all select * from u_differs
    union all select * from u_over
    union all select * from u_known
    union all select * from u_table
)

select
    substr(md5(concat_ws('|', unit_kind, cik, key_a, key_b, family)), 1, 16) as unit_key
    , *
from every_unit
