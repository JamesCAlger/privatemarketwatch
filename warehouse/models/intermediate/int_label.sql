-- The label row (text slice L task L1, 2026-11-27): one row per (accession, context_id) for every context of every
-- parsed filing of the five funds that carries an investment identifier label (int_context_feature.identifier_label,
-- the typed member of the InvestmentIdentifierAxis). The label is the name of the XBRL member that identifies a
-- position. It is the second source for an issuer and an instrument (the printed page is the first); this model cuts
-- nothing out of it. Splitting it into issuer and instrument is the next model (L3).
--
-- label_filed             the label exactly as filed, never changed.
-- label                   label_filed, except where a relabel correction applies: then the corrected label.
-- relabel_correction_id   the correction (stg_correction kind relabel, store wrapper:relabelled_contexts) that set it,
--                         read straight from stg_correction (no path to production; ruling 10); else null.
-- affiliation_*           the affiliation segment ("Non-Affiliated Issuer") by 1-based character position in `label`;
--                         pattern: seed label_part_pattern (part affiliation), the same for every fund.
-- row_number, _start, _end   the trailing number a filer adds to make a member unique ("Kaseya, Inc. 2"), located in
--                         `label`, not removed. Pattern: seed label_part_pattern (row_number, row_number_exclude).
--                         Two guards keep a number that is part of a name from being taken:
--                           row_number_shape_excluded  the digits end a tranche or series name (Class E1): not taken.
--                           row_number_held            the page prints the same number at the end of a text cell of
--                                                      the label's own printed row (a published position of
--                                                      int_page_position): the number is part of the printed name
--                                                      ("Pikes Peak CLO 3"), so it is not taken and is held here. It
--                                                      is held for every context of the filing that has the same
--                                                      label. This reads the page only to refuse a row number; the
--                                                      issuer and the instrument are not read from it here.
-- marker_*                the position of the fund's marker phrase where a fund rule declares one (reading_rules
--                         target label_marker, action label_marker; parameter {"phrase": ..., "source_grade": ...}),
--                         dated by valid_from and valid_to against the filing's period end; located by the phrase,
--                         case ignored, first occurrence; not removed.
-- Every located part carries the rule that located it and its grade (affiliation_rule_id/_grade, row_number_rule_id/
-- _grade, marker_rule_id/_grade). Agreement with the page is consistency, not correctness: no page was read by a
-- person, and the patterns are not accepted by any check.
with filing as (
    select accession, cik, document_period_end_date as report_date
    from {{ ref('stg_filed_filing') }}
)

, labelled as (
    select f.accession, f.context_id, ff.cik, ff.report_date, f.identifier_label as label_filed
    from {{ ref('int_context_feature') }} f
    join filing ff on ff.accession = f.accession
    where f.identifier_label is not null
)

, relabel as (
    -- a relabel read straight from stg_correction (the wrapper copy; no production path, controller ruling 10). It
    -- applies where its expected label is the label as filed on that context and its text is not empty and differs
    -- from the filed label (the screen's expected_value_differs rule and int_correction_application's equal rule,
    -- restated here). Two relabels of one context with different text apply neither (the screen's conflict rule).
    -- int_correction_application records the outcome on its own side; tests/int_label_relabels.sql ties the two.
    select c.accession, c.context_id, min(c.correction_id) as correction_id, min(c.value) as label_after
    from {{ ref('stg_correction') }} c
    join (
        select accession, context_id, identifier_label from {{ ref('int_context_feature') }}
        where identifier_label is not null
    ) f on f.accession = c.accession and f.context_id = c.context_id
    where c.kind = 'relabel' and c.expected_value = f.identifier_label
      and trim(coalesce(c.value, '')) <> '' and c.value <> f.identifier_label
    group by 1, 2
    having count(distinct c.value) = 1
)

, base as (
    select
        l.accession
        , l.context_id
        , l.cik
        , l.report_date
        , l.label_filed
        , coalesce(r.label_after, l.label_filed) as label
        , r.correction_id as relabel_correction_id
    from labelled l
    left join relabel r on r.accession = l.accession and r.context_id = l.context_id
)

, parts as (
    {{ label_parts('base') }}
)

, marker_rule as (
    select
        rule_id
        , cik
        , valid_from
        , valid_to
        , json_extract_string(parameter, '$.phrase') as phrase
        , json_extract_string(parameter, '$.source_grade') as source_grade
    from {{ ref('stg_reading_rule') }}
    where action = 'label_marker'
)

, marked as (
    select
        p.*
        , m.rule_id as marker_rule_id
        , m.source_grade as marker_grade
        , case when m.rule_id is not null and strpos(lower(p.label), lower(m.phrase)) > 0
               then strpos(lower(p.label), lower(m.phrase)) end as marker_start
        , length(m.phrase) as marker_length
    from parts p
    left join marker_rule m
        on m.cik = p.cik
        and (m.valid_from is null or p.report_date >= m.valid_from)
        and (m.valid_to is null or p.report_date <= m.valid_to)
)

, page_printed as (
    -- a candidate row number the page prints at the end of a text cell of the label's own printed row
    select distinct c.accession, c.label, c.row_number_text
    from parts c
    join {{ ref('int_page_position') }} pp
        on pp.accession = c.accession and pp.context_id = c.context_id and pp.is_published
    join {{ ref('int_page_cell_column') }} cc
        on cc.accession = pp.accession and cc.table_index = pp.table_index and cc.row_index = pp.row_index
    where c.row_number_text is not null
      and cc.shape = 'text'
      and regexp_matches(trim(regexp_replace(cc.text, '\(\s*\d{1,3}\s*\)', '', 'g')),
                         '(^|[^0-9])' || c.row_number_text || '$')
)

select
    m.accession
    , m.context_id
    , m.cik
    , m.report_date
    , m.label_filed
    , m.label
    , m.relabel_correction_id
    , m.affiliation_text
    , m.affiliation_lead_start
    , m.affiliation_start
    , m.affiliation_end
    , m.affiliation_rule_id
    , m.affiliation_grade
    , case when pg.accession is null then m.row_number_text end as row_number
    , case when pg.accession is null then m.row_number_start end as row_number_start
    , case when pg.accession is null then m.row_number_end end as row_number_end
    , case when pg.accession is null then m.row_number_rule_id end as row_number_rule_id
    , case when pg.accession is null then m.row_number_grade end as row_number_grade
    , m.row_number_shape_excluded
    , case when pg.accession is not null then m.row_number_text end as row_number_held
    , case when m.marker_start is not null then substr(m.label, m.marker_start, m.marker_length) end as marker_text
    , m.marker_start
    , case when m.marker_start is not null then m.marker_start + m.marker_length - 1 end as marker_end
    , case when m.marker_start is not null then m.marker_rule_id end as marker_rule_id
    , case when m.marker_start is not null then m.marker_grade end as marker_grade
from marked m
left join page_printed pg
    on pg.accession = m.accession and pg.label = m.label and pg.row_number_text = m.row_number_text
