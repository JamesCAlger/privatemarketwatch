-- Text slice L task L3: the real label_split rules (stg_reading_rule, from the wrapper copies) on 14 invented labels, to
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
        ('whole_or_dash', date '2022-09-30', 'Cadence - Southwick, Inc.', true, 'Cadence', 'Southwick, Inc.'),
        ('whole_or_dash', date '2023-03-31', 'Loan Depot Inc', true, 'Loan Depot Inc', null),
        ('marker_or_lien', date '2023-03-31', 'Software', false, null, null),
        ('marker_or_lien', date '2023-03-31', 'Software Avetta Artifact Bidco, Inc.', false, null, null)
    ) t(fmt, valid_from, label, fits, issuer, instrument)
)
, rule as (
    select rule_id, valid_from, json_extract_string(parameter, '$.format') as fmt
        , json_extract_string(parameter, '$.pattern') as pattern
        , from_json(json_extract(parameter, '$.parts'), '["VARCHAR"]') as parts
    from {{ ref('stg_reading_rule') }} where action = 'label_split'
)
, got as (
    select
        e.*
        , r.rule_id
        , regexp_full_match(e.label, r.pattern) as got_fits
        , nullif({{ label_group('e.label', 'r.pattern', "coalesce(list_position(r.parts, 'issuer'), 0)") }}, '') as got_issuer
        , nullif({{ label_group('e.label', 'r.pattern', "coalesce(list_position(r.parts, 'instrument_text'), 0)") }}, '') as got_instrument
    from expected e
    left join rule r on r.fmt = e.fmt and r.valid_from = e.valid_from
)
select fmt, valid_from, label, fits, got_fits, issuer, got_issuer, instrument, got_instrument
from got
where got_fits is distinct from fits
   or (fits and (got_issuer is distinct from issuer or got_instrument is distinct from instrument))
