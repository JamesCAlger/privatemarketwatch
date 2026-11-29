-- Text slice L task L3: the real label_split rules (stg_reading_rule, from the wrapper copies) on 22 labels (invented, and one real known-wrong case), to
-- show what they cut and what they do not. A rule is named by its format and first date (no fund is named in a test):
-- 'comma' from 2022-09-30 (the one whose instrument must hold an instrument word), 'comma' from 2023-03-31 (instrument
-- starts with a listed word, optional), 'whole_or_dash' from 2022-09-30 and from 2023-03-31, 'marker_or_lien' from
-- 2023-03-31. Each row: the rule, a label (read as core: these labels have no decoration), whether the rule fits, and the
-- issuer and instrument it gives.
-- FALSE-POSITIVE CASES: an issuer holding an instrument word ("Common Spirit Health", "Loan Depot Inc", "Preferred
-- Apartment Communities") is not cut: the first comma rule has no comma to cut at and does not fit (unparsed in the
-- model), the second keeps the whole name as the issuer. A label that is a heading text only does not fit the
-- marker_or_lien rule.
-- FORMER WRONG CUT (repaired in L2 fix round 1): the first comma rule used to cut at the LAST comma that is followed by a
-- text with an instrument word, so "Acme Corp, Warrant to purchase up to 1,088,780 units" was cut inside the count (issuer
-- "Acme Corp, Warrant to purchase up to 1,088", instrument "780 units"). A comma between two digits no longer ends the
-- instrument text; the row now asserts issuer "Acme Corp" and the whole phrase. Ceiling 0. Not run in the CI fixture (its
-- wrapper copy holds no label_split rule).
{{ config(enabled=not var('ci_fixture', false)) }}
with expected as (
    select * from (values
        ('comma', date '2022-09-30', 'Common Spirit Health', false, null, null),
        ('comma', date '2022-09-30', 'Loan Depot Inc', false, null, null),
        ('comma', date '2022-09-30', 'Preferred Apartment Communities, Common stock', true, 'Preferred Apartment Communities', 'Common stock'),
        ('comma', date '2022-09-30', 'Loan Depot Inc, First lien senior secured loan', true, 'Loan Depot Inc', 'First lien senior secured loan'),
        ('comma', date '2022-09-30', 'Acme Corp, Warrant to purchase up to 1,088,780 units', true, 'Acme Corp', 'Warrant to purchase up to 1,088,780 units'),
        ('comma', date '2023-03-31', 'Common Spirit Health', true, 'Common Spirit Health', null),
        ('comma', date '2023-03-31', 'Preferred Apartment Communities', true, 'Preferred Apartment Communities', null),
        ('comma', date '2023-03-31', 'Loan Depot Inc, First lien senior secured loan', true, 'Loan Depot Inc', 'First lien senior secured loan'),
        ('comma', date '2023-03-31', 'Acme Corp, Warrant to purchase up to 1,088,780 units', true, 'Acme Corp, Warrant to purchase up to 1,088,780 units', null),
        ('whole_or_dash', date '2022-09-30', 'Common Spirit Health', true, 'Common Spirit Health', null),
        -- ruling 22: the dash rules cut with the page rule's guard: a company name with a dash stays whole, an instrument is cut
        ('whole_or_dash', date '2022-09-30', 'Cadence - Southwick, Inc.', true, 'Cadence - Southwick, Inc.', null),
        ('whole_or_dash', date '2023-03-31', 'Cadence - Southwick, Inc.', true, 'Cadence - Southwick, Inc.', null),
        ('whole_or_dash', date '2023-03-31', 'Hercules Borrower, LLC (dba The Vincit Group) - Class A Units', true, 'Hercules Borrower, LLC (dba The Vincit Group)', 'Class A Units'),
        ('whole_or_dash', date '2023-03-31', 'Foo - Mezzanine Tranche', true, 'Foo - Mezzanine Tranche', null),
        ('whole_or_dash', date '2023-03-31', 'Loan Depot Inc', true, 'Loan Depot Inc', null),
        -- KNOWN WRONG NON-CUT (final fix wave, ruling 23 D1; a limit, not a pass): a real instrument that ends in a legal form ("A2 Units
        -- Emerald JV LP") is refused by tail_is_name, so the whole label stays the issuer. Measured 229 such contexts of one rule, all
        -- unpublished, 0 published (scripts/text/q_lf_label_refusals.sql). The row asserts the wrong reading so that a change shows.
        ('whole_or_dash', date '2022-09-30', 'AGI Group Holdings LP - A2 Units Emerald JV LP', true, 'AGI Group Holdings LP - A2 Units Emerald JV LP', null),
        -- the bracket guard (L11 A1): a separator inside a bracket the head opened, the tail's one bracket its last character: cut, the bracket goes
        -- back to the issuer. FALSE POSITIVES, each stays whole: the bracket is not the tail's end; it is not opened in the head; no instrument word
        ('whole_or_dash', date '2023-03-31', 'Foo (Bar - Class A Units)', true, 'Foo (Bar)', 'Class A Units'),
        ('whole_or_dash', date '2023-03-31', 'Foo (Bar - Class A) Units', true, 'Foo (Bar - Class A) Units', null),
        ('whole_or_dash', date '2023-03-31', 'Foo - Class A Units)', true, 'Foo - Class A Units)', null),
        ('whole_or_dash', date '2023-03-31', 'Foo (Bar - Mezzanine Tranche)', true, 'Foo (Bar - Mezzanine Tranche)', null),
        -- L11 fix round 1 (review M2), the narrower guard: a tail with a balanced inner bracket plus the closing one is not moved back and not
        -- refused: the plain cut is made, a KNOWN WRONG CUT (a limit, not a pass; 0 label cuts of this shape, q_l11f_unbalanced_cut.sql). Here
        -- and not in the generator's cases, where it would change the rule ids of two funds
        ('whole_or_dash', date '2023-03-31', 'Foo (Bar - Series A (Voting) Units)', true, 'Foo (Bar', 'Series A (Voting) Units)'),
        ('marker_or_lien', date '2023-03-31', 'Software', false, null, null),
        ('marker_or_lien', date '2023-03-31', 'Software Avetta Artifact Bidco, Inc.', false, null, null)
    ) t(fmt, valid_from, label, fits, issuer, instrument)
)
, rule as (
    select rule_id, valid_from, json_extract_string(parameter, '$.format') as fmt
        , json_extract_string(parameter, '$.pattern') as pattern
        , from_json(json_extract(parameter, '$.parts'), '["VARCHAR"]') as parts
        , json_extract_string(parameter, '$.cut.separator') as cut_separator
        , json_extract_string(parameter, '$.cut.occurrence') as cut_occurrence
        , json_extract_string(parameter, '$.cut.instrument_words') as cut_words
        , json_extract_string(parameter, '$.cut.tail_is_name') as cut_tail_is_name
    from {{ ref('stg_reading_rule') }} where action = 'label_split'
)
, got0 as (
    select
        e.*, r.cut_separator, r.cut_occurrence, r.cut_words, r.cut_tail_is_name
        , r.rule_id
        , regexp_full_match(e.label, r.pattern) as got_fits
        , nullif({{ label_group('e.label', 'r.pattern', "coalesce(list_position(r.parts, 'issuer'), 0)") }}, '') as got_issuer
        , nullif({{ label_group('e.label', 'r.pattern', "coalesce(list_position(r.parts, 'instrument_text'), 0)") }}, '') as got_instrument
    from expected e
    left join rule r on r.fmt = e.fmt and r.valid_from = e.valid_from
)
, got as (
    select * exclude (got_issuer, got_instrument, cut_head, cut_tail, txt)
        , case when cut_separator is not null then cut_head else got_issuer end as got_issuer
        , case when cut_separator is not null then cut_tail else got_instrument end as got_instrument
    from ({{ label_dash_cut('(select *, got_issuer as txt from got0)') }})
)
select fmt, valid_from, label, fits, got_fits, issuer, got_issuer, instrument, got_instrument
from got
where got_fits is distinct from fits
   or (fits and (got_issuer is distinct from issuer or got_instrument is distinct from instrument))
