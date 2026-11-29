-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true, which only warehouse/ci/run_fixture_build.py
-- passes). Text slice L task L10, the names counterpart of ci_fixture_expected_roles.sql, _amounts, _rates and _corrections: the
-- issuer and instrument each fixture position must get from the label (int_label, int_label_read, int_label_part,
-- int_label_outcome), from the printed page (int_page_name_cell), from the two together (int_text_name_read, _held, _withheld,
-- _finding, _agreement, _constraint) and after corrections (int_correction_name, int_name_corrected). Returns every expectation
-- that does not hold and every row it covers that has no expectation, so a rule change that moves a name fails CI until this
-- list is updated.
--
-- The cases (fund 1 is 0000000001, fund 2 0000000002, fund 3 0000000003; all names are invented):
--   label formats   pipe (c-3, c-33, c-34, c-36, c-38, c-40 to c-42), comma (c-32), whole-or-dash with a cut at " - " (c-31 cut,
--                   c-37 refused, plain labels such as c-35), the head format with a head cut at the printed headings (fund 3 c-2,
--                   c-4); the global default where a fund has no label rule (fund 2 c-2).
--   label parts     a trailing row number and an affiliation segment (c-33), a trailing number the page prints as part of the name,
--                   so it is held and stays in the issuer (c-35), a relabel (c-19: the label as filed and the corrected label),
--                   a head label whose brand is not the printed brand: unparsed head_brand_not_found, read whole (fund 3 c-3).
--   page cells      an own issuer cell, an empty cell carried from the row above that has facts (c-7, c-8, c-24, c-25, c-34, fund 3
--                   c-4, c-42), a heading row directly above a position that must not become the issuer (c-36: carry_from_heading),
--                   a carry that must not cross a schedule boundary (c-40: the first row of the second schedule; the first schedule's
--                   last row has an issuer cell and facts), an instrument column (the second schedule, fund 3), a cut at " - " (c-31),
--                   a cut refused with its tail held, for each reason (c-37 tail_is_name, c-38 no_instrument_word: one-name cell),
--                   a row whose width differs from the table's, so the page gives no issuer (c-3: six cells in a table five wide), a
--                   fund with no page rule (fund 2 c-2).
--   the read        the page leads, the label is the check: agree (grade checked), differ (the page value published, untested, the
--                   label value held: c-41 case only, c-42 different), not_compared (fund 3 c-3: its label is unparsed, ruling 38), page_only (c-10, fund 3 c-3 instrument), label_only
--                   (the page gives none: c-3, c-36, c-40, fund 2 c-2). A page rule with no instrument column withholds the label's
--                   instrument (c-3, c-4, c-7, ...; c-38 with the cell's held tail), it is never published.
--   corrections     c-4 reproduced by the read, c-32 applied (the read gives 'Pavo Corp'), c-36 instrument_withheld, c-35
--                   page_rule_gives_no_instrument, c-91 applied (the read has none). Final fix wave (ruling 34): c-27 and c-91 are
--                   published only after corrections. L11 part B: their printed rows are found after corrections
--                   (int_name_corrected_page_cell, by principal for c-27 and by cost for c-91): c-27 status page_row_after_corrections
--                   with the printed issuer "Sigma Corp" and its label's instrument withheld (the page rule has no instrument column,
--                   ruling 19); c-91's corrected issuer equals the printed one (differs_from_page false), its instrument row empty. The class label_text_over_page is not shown: it
--                   needs a published position whose page and label differ and a correction equal to the label, and the fixture has
--                   none that a correction can reach (the position that differs is in fund 3 and has no correction).
-- A passing fixture shows the rules run as stated on invented rows. It does not show that any name is right: agreement of page and
-- label is consistency, and no page was read by a person.
{{ config(enabled=var('ci_fixture', false)) }}
with rule_format as (
    select rule_id, json_extract_string(parameter, '$.format') as format
    from {{ ref('stg_reading_rule') }}
    where action = 'label_split'
)

, scope_label as (
    -- the contexts whose label parts are asserted one by one
    select * from (values
          ('0000000001', 'c-31'), ('0000000001', 'c-32'), ('0000000001', 'c-33'), ('0000000001', 'c-34'), ('0000000001', 'c-35')
        , ('0000000001', 'c-36'), ('0000000001', 'c-37'), ('0000000001', 'c-38'), ('0000000001', 'c-40'), ('0000000001', 'c-41')
        , ('0000000001', 'c-42'), ('0000000003', 'c-2'), ('0000000003', 'c-3'), ('0000000003', 'c-4')
    ) v(cik, context_id)
)

-- ---- the label: which rule reads it, and what became of it --------------------------------------------------------------
, expected_outcome as (
    select * from (values
          ('0000000001', 'c-3', 'split', cast(null as varchar), 'pipe')
        , ('0000000001', 'c-12', 'issuer_only', null, 'whole_or_dash')
        , ('0000000001', 'c-31', 'split', null, 'whole_or_dash')
        , ('0000000001', 'c-32', 'split', null, 'comma')
        , ('0000000001', 'c-33', 'split', null, 'pipe')
        , ('0000000001', 'c-34', 'split', null, 'pipe')
        , ('0000000001', 'c-35', 'issuer_only', null, 'whole_or_dash')
        , ('0000000001', 'c-36', 'split', null, 'pipe')
        , ('0000000001', 'c-37', 'issuer_only', null, 'whole_or_dash')
        , ('0000000001', 'c-38', 'split', null, 'pipe')
        , ('0000000001', 'c-40', 'split', null, 'pipe')
        , ('0000000001', 'c-41', 'split', null, 'pipe')
        , ('0000000001', 'c-42', 'split', null, 'pipe')
        , ('0000000002', 'c-2', 'issuer_only', null, 'default')
        , ('0000000003', 'c-2', 'split', null, 'head_and_lien')
        , ('0000000003', 'c-3', 'unparsed', 'head_brand_not_found', 'default')
        , ('0000000003', 'c-4', 'split', null, 'head_and_lien')
    ) v(cik, context_id, outcome, unparsed_reason, format)
)

, actual_outcome as (
    select o.cik, o.context_id, o.outcome, o.unparsed_reason, coalesce(f.format, 'default') as format
    from {{ ref('int_label_outcome') }} o
    left join rule_format f on f.rule_id = o.rule_id
)

, expected_part as (
    select * from (values
          ('0000000001', 'c-31', 'issuer', -1, 'Rowan Holdings')
        , ('0000000001', 'c-31', 'instrument_text', -1, 'Class A units')
        , ('0000000001', 'c-32', 'issuer', -1, 'Pavo Corp')
        , ('0000000001', 'c-32', 'instrument_text', -1, 'First lien term loan')
        , ('0000000001', 'c-33', 'issuer', -1, 'Quill Corp')
        , ('0000000001', 'c-33', 'instrument_text', -1, 'Second lien loan')
        , ('0000000001', 'c-33', 'row_number', -1, '2')
        , ('0000000001', 'c-33', 'affiliation_marker', -1, 'Non-Affiliated Issuer')
        , ('0000000001', 'c-34', 'issuer', -1, 'Quill Corp')
        , ('0000000001', 'c-34', 'instrument_text', -1, 'Senior note')
        , ('0000000001', 'c-35', 'issuer', -1, 'Rune CLO 3')
        , ('0000000001', 'c-36', 'issuer', -1, 'Sable Health')
        , ('0000000001', 'c-36', 'instrument_text', -1, 'First lien term loan')
        , ('0000000001', 'c-37', 'issuer', -1, 'Ember Holdings - Common Stock Holdings LLC')
        , ('0000000001', 'c-38', 'issuer', -1, 'Ash - Birch Partners')
        , ('0000000001', 'c-38', 'instrument_text', -1, 'Term loan')
        , ('0000000001', 'c-40', 'issuer', -1, 'Tau Corp')
        , ('0000000001', 'c-40', 'instrument_text', -1, 'Bridge loan')
        , ('0000000001', 'c-41', 'issuer', -1, 'Upsilon Corp')
        , ('0000000001', 'c-41', 'instrument_text', -1, 'Term Loan')
        , ('0000000001', 'c-42', 'issuer', -1, 'Upsilon Corp')
        , ('0000000001', 'c-42', 'instrument_text', -1, 'Revolving credit facility')
        , ('0000000003', 'c-2', 'heading_text', 1, 'Software')
        , ('0000000003', 'c-2', 'heading_text', 0, 'Zephyr')
        , ('0000000003', 'c-2', 'issuer', -1, 'Zephyr Holdings LLC')
        , ('0000000003', 'c-2', 'instrument_text', -1, 'First Lien Secured Debt - Term Loan')
        , ('0000000003', 'c-3', 'issuer', -1, 'Software Nimbus Holdings LLC First Lien Secured Debt - Term Loan')
        , ('0000000003', 'c-4', 'heading_text', 1, 'Software')
        , ('0000000003', 'c-4', 'heading_text', 0, 'Zephyr')
        , ('0000000003', 'c-4', 'issuer', -1, 'Zephyr Holdings LLC')
        , ('0000000003', 'c-4', 'instrument_text', -1, 'First Lien Secured Debt - Revolver')
    ) v(cik, context_id, part, level, text)
)

, actual_part as (
    select l.cik, p.context_id, p.part, coalesce(p.level, -1) as level, p.text
    from {{ ref('int_label_part') }} p
    join {{ ref('int_label') }} l on l.accession = p.accession and l.context_id = p.context_id
    join scope_label s on s.cik = l.cik and s.context_id = p.context_id
)

-- the label's own decorations: a row number taken, a row number held (the page prints it as part of the name), a relabel
, expected_label as (
    select * from (values
          ('0000000001', 'c-33', 'Quill Corp | Second lien loan 2 | Non-Affiliated Issuer', 'Quill Corp | Second lien loan 2 | Non-Affiliated Issuer', '2', cast(null as varchar), 'Non-Affiliated Issuer', false)
        , ('0000000001', 'c-35', 'Rune CLO 3', 'Rune CLO 3', null, '3', null, false)
        , ('0000000001', 'c-19', 'Mu Fund LP | LP interest', 'Mu Fund LP | LP interest (relabelled)', null, null, null, true)
    ) v(cik, context_id, label_filed, label, row_number, row_number_held, affiliation_text, relabelled)
)

, actual_label as (
    select cik, context_id, label_filed, label, row_number, row_number_held, affiliation_text, relabel_correction_id is not null as relabelled
    from {{ ref('int_label') }}
    where (cik, context_id) in (('0000000001', 'c-33'), ('0000000001', 'c-35'), ('0000000001', 'c-19'))
)

-- ---- the printed page -------------------------------------------------------------------------------------------------
-- page rule: its instrument column ('-' for none) and its cut separator ('-' for none)
, expected_page as (
    select * from (values
          ('0000000001', 'c-3', cast(null as varchar), cast(null as varchar), 'no_issuer_cell', cast(null as varchar), cast(null as varchar), cast(null as varchar), cast(null as varchar), cast(null as varchar), cast(null as varchar), '-', ' - ')
        , ('0000000001', 'c-4', 'Beta LLC', 'own', null, null, null, 'no_separator', null, null, null, '-', ' - ')
        , ('0000000001', 'c-7', 'Gamma Holdings', 'carried', null, null, null, null, null, null, null, '-', ' - ')
        , ('0000000001', 'c-24', 'Theta Group', 'carried', null, null, null, null, null, null, null, '-', ' - ')
        , ('0000000001', 'c-31', 'Rowan Holdings', 'own', null, 'Class A units', 'cut', 'cut', null, null, null, '-', ' - ')
        , ('0000000001', 'c-32', 'Pavo Corp', 'own', null, null, null, 'no_separator', null, null, null, '-', ' - ')
        , ('0000000001', 'c-33', 'Quill Corp', 'own', null, null, null, 'no_separator', null, null, null, '-', ' - ')
        , ('0000000001', 'c-34', 'Quill Corp', 'carried', null, null, null, null, null, null, null, '-', ' - ')
        , ('0000000001', 'c-35', 'Rune CLO 3', 'own', null, null, null, 'no_separator', null, null, null, '-', ' - ')
        , ('0000000001', 'c-36', null, null, 'carry_from_heading', null, null, null, null, null, 'Healthcare', '-', ' - ')
        , ('0000000001', 'c-37', 'Ember Holdings - Common Stock Holdings LLC', 'own', null, null, null, 'refused', 'tail_is_name', 'Common Stock Holdings LLC', null, '-', ' - ')
        , ('0000000001', 'c-38', 'Ash - Birch Partners', 'own', null, null, null, 'refused', 'no_instrument_word', 'Birch Partners', null, '-', ' - ')
        , ('0000000001', 'c-40', null, null, 'no_issuer_cell', 'Bridge loan', 'column', null, null, null, null, 'type', '-')
        , ('0000000001', 'c-41', 'Upsilon Corp', 'own', null, 'Term loan', 'column', null, null, null, null, 'type', '-')
        , ('0000000001', 'c-42', 'Upsilon Corp', 'carried', null, 'Revolver', 'column', null, null, null, null, 'type', '-')
        , ('0000000002', 'c-2', null, null, 'no_rule', null, null, null, null, null, null, '-', '-')
        , ('0000000003', 'c-2', 'Zephyr Holdings LLC', 'own', null, 'First Lien Secured Debt - Term Loan', 'column', null, null, null, null, 'investmenttype', '-')
        , ('0000000003', 'c-4', 'Zephyr Holdings LLC', 'carried', null, 'First Lien Secured Debt - Revolver', 'column', null, null, null, null, 'investmenttype', '-')
        , ('0000000003', 'c-3', 'Nimbus Holdings LLC', 'own', null, 'First Lien Secured Debt - Term Loan', 'column', null, null, null, null, 'investmenttype', '-')
    ) v(cik, context_id, issuer_text, issuer_origin, issuer_reason, instrument_text, instrument_origin, instrument_cut, cut_refusal
        , cell_instrument_tail, refused_carry_text, instrument_column, cut_separator)
)

, actual_page as (
    select c.cik, c.context_id, c.issuer_text, c.issuer_origin, c.issuer_reason, c.instrument_text, c.instrument_origin
        , c.instrument_cut, c.cut_refusal, c.cell_instrument_tail, c.refused_carry_text
        , coalesce(r.instrument_column, '-') as instrument_column, coalesce(r.cut_separator, '-') as cut_separator
    from {{ ref('int_page_name_cell') }} c
    left join {{ ref('int_page_name_rule') }} r on r.rule_id = c.rule_id
    where (c.cik, c.context_id) in (select cik, context_id from (values
          ('0000000001', 'c-3'), ('0000000001', 'c-4'), ('0000000001', 'c-7'), ('0000000001', 'c-24'), ('0000000001', 'c-31')
        , ('0000000001', 'c-32'), ('0000000001', 'c-33'), ('0000000001', 'c-34'), ('0000000001', 'c-35'), ('0000000001', 'c-36')
        , ('0000000001', 'c-37'), ('0000000001', 'c-38'), ('0000000001', 'c-40'), ('0000000001', 'c-41'), ('0000000001', 'c-42')
        , ('0000000002', 'c-2'), ('0000000003', 'c-2'), ('0000000003', 'c-3'), ('0000000003', 'c-4')) t(cik, context_id))
)

-- ---- the read: one value per part, the page leading ---------------------------------------------------------------------------
, expected_read as (
    select * from (values
          ('0000000001', 'c-3', 'issuer', 'Acme Corp', 'label', 'untested', 'label_only', cast(null as varchar), cast(null as varchar))
        , ('0000000001', 'c-4', 'issuer', 'Beta LLC', 'page', 'checked', 'agree', null, 'Beta LLC')
        , ('0000000001', 'c-10', 'issuer', 'Operating account', 'page', 'untested', 'page_only', null, null)
        , ('0000000001', 'c-31', 'issuer', 'Rowan Holdings', 'page', 'checked', 'agree', null, 'Rowan Holdings')
        , ('0000000001', 'c-31', 'instrument_text', 'Class A units', 'page', 'checked', 'agree', null, 'Class A units')
        , ('0000000001', 'c-32', 'issuer', 'Pavo Corp', 'page', 'checked', 'agree', null, 'Pavo Corp')
        , ('0000000001', 'c-33', 'issuer', 'Quill Corp', 'page', 'checked', 'agree', null, 'Quill Corp')
        , ('0000000001', 'c-34', 'issuer', 'Quill Corp', 'page', 'checked', 'agree', null, 'Quill Corp')
        , ('0000000001', 'c-35', 'issuer', 'Rune CLO 3', 'page', 'checked', 'agree', null, 'Rune CLO 3')
        , ('0000000001', 'c-36', 'issuer', 'Sable Health', 'label', 'untested', 'label_only', null, null)
        , ('0000000001', 'c-37', 'issuer', 'Ember Holdings - Common Stock Holdings LLC', 'page', 'checked', 'agree', null, 'Ember Holdings - Common Stock Holdings LLC')
        , ('0000000001', 'c-38', 'issuer', 'Ash - Birch Partners', 'page', 'checked', 'agree', null, 'Ash - Birch Partners')
        , ('0000000001', 'c-40', 'issuer', 'Tau Corp', 'label', 'untested', 'label_only', null, null)
        , ('0000000001', 'c-40', 'instrument_text', 'Bridge loan', 'page', 'checked', 'agree', null, 'Bridge loan')
        , ('0000000001', 'c-41', 'issuer', 'Upsilon Corp', 'page', 'checked', 'agree', null, 'Upsilon Corp')
        , ('0000000001', 'c-41', 'instrument_text', 'Term loan', 'page', 'untested', 'differ', 'case_only', 'Term Loan')
        , ('0000000001', 'c-42', 'issuer', 'Upsilon Corp', 'page', 'checked', 'agree', null, 'Upsilon Corp')
        , ('0000000001', 'c-42', 'instrument_text', 'Revolver', 'page', 'untested', 'differ', 'different', 'Revolving credit facility')
        , ('0000000002', 'c-2', 'issuer', 'Omega Corp | Term loan', 'label', 'untested', 'label_only', null, null)
        , ('0000000003', 'c-2', 'issuer', 'Zephyr Holdings LLC', 'page', 'checked', 'agree', null, 'Zephyr Holdings LLC')
        , ('0000000003', 'c-2', 'instrument_text', 'First Lien Secured Debt - Term Loan', 'page', 'checked', 'agree', null, 'First Lien Secured Debt - Term Loan')
        -- L11 fix round 1 (ruling 38): c-3's label is unparsed (its value is the whole-label fallback): not compared, no held row, no finding
        , ('0000000003', 'c-3', 'issuer', 'Nimbus Holdings LLC', 'page', 'untested', 'not_compared', null, 'Software Nimbus Holdings LLC First Lien Secured Debt - Term Loan')
        , ('0000000003', 'c-3', 'instrument_text', 'First Lien Secured Debt - Term Loan', 'page', 'untested', 'page_only', null, null)
        , ('0000000003', 'c-4', 'issuer', 'Zephyr Holdings LLC', 'page', 'checked', 'agree', null, 'Zephyr Holdings LLC')
        , ('0000000003', 'c-4', 'instrument_text', 'First Lien Secured Debt - Revolver', 'page', 'checked', 'agree', null, 'First Lien Secured Debt - Revolver')
    ) v(cik, context_id, part, value, source, grade, status, difference_kind, other_value)
)

, scope_read as (
    select cik, context_id from expected_read group by 1, 2
)

, actual_read as (
    select r.cik, r.context_id, r.part, r.value, r.source, r.grade, r.status, r.difference_kind, r.other_value
    from {{ ref('int_text_name_read') }} r
    where r.is_published and r.level is null and r.part in ('issuer', 'instrument_text')
      and (r.cik, r.context_id) in (select cik, context_id from scope_read)
)

-- ---- what is held: a disagreement or a failed constraint, beside the field --------------------------------------------------
, expected_held as (
    select * from (values
          ('0000000001', 'c-41', 'N5_instrument_page_label', 'case_only', cast(null as varchar))
        , ('0000000001', 'c-42', 'N5_instrument_page_label', 'different', null)
        , ('0000000003', 'c-3', 'N9_head_is_headings', null, 'head_brand_not_found')
    ) v(cik, context_id, constraint_name, difference_kind, reason)
)

, actual_held as (
    select cik, context_id, constraint_name, difference_kind, reason from {{ ref('int_text_name_held') }}
)

-- the findings: one per fund, constraint and rule pair
, expected_finding as (
    select * from (values
          ('0000000001', 'N5_instrument_page_label', 2)
        , ('0000000003', 'N9_head_is_headings', 1)
    ) v(cik, constraint_name, positions)
)

, actual_finding as (
    select cik, constraint_name, positions from {{ ref('int_text_name_finding') }}
)

-- the label's instrument that is not published (the page rule has no instrument column and the cell gives none), with the cell's tail
, expected_withheld as (
    select * from (values
          ('0000000001', 'c-3', 'First lien term loan', cast(null as varchar))
        , ('0000000001', 'c-4', 'Second lien loan', null)
        , ('0000000001', 'c-7', 'Term loan', null)
        , ('0000000001', 'c-8', 'Revolver', null)
        , ('0000000001', 'c-17', 'Delayed draw term loan', null)
        , ('0000000001', 'c-18', 'Membership interest', null)
        , ('0000000001', 'c-20', 'Common equity', null)
        , ('0000000001', 'c-21', 'Revolver', null)
        , ('0000000001', 'c-24', 'Tranche A', null)
        , ('0000000001', 'c-25', 'Tranche B', null)
        , ('0000000001', 'c-32', 'First lien term loan', null)
        , ('0000000001', 'c-33', 'Second lien loan', null)
        , ('0000000001', 'c-34', 'Senior note', null)
        , ('0000000001', 'c-36', 'First lien term loan', null)
        , ('0000000001', 'c-38', 'Term loan', 'Birch Partners')
    ) v(cik, context_id, value, cell_tail)
)

, actual_withheld as (
    select cik, context_id, value, cell_tail from {{ ref('int_text_name_withheld') }}
)

-- the constraints: positions that fail each (every other constraint passes or is not applicable on every position)
, expected_constraint as (
    select * from (values
          ('N1_label_rebuild', 0), ('N2_issuer_present', 0), ('N3_page_part_source', 0), ('N4_issuer_page_label', 0)
        , ('N5_instrument_page_label', 2), ('N6_debt_instrument_facts', 0), ('N7_equity_instrument_no_spread', 0)
        , ('N8_carried_issuer_label', 0), ('N9_head_is_headings', 1), ('N10_issuer_text_clean', 0)
    ) v(constraint_name, failures)
)

, actual_constraint as (
    select constraint_name, count(*) filter (where result = 'fail') as failures
    from {{ ref('int_text_name_constraint') }}
    group by 1
)

-- N2: every published fixture position has an issuer from the page or the label (28 positions: 24 + 1 + 3)
, n2_positions as (
    select count(*) filter (where result = 'pass') as passes, count(*) as evaluated
    from {{ ref('int_text_name_constraint') }} where constraint_name = 'N2_issuer_present'
)

-- the share of positions whose page and label agree, per fund and part (reported, not gated)
, expected_agreement as (
    select * from (values
          ('0000000001', 'issuer', 24, 20, 20, 1, 3)
        , ('0000000001', 'instrument_text', 4, 4, 2, 0, 0)
        , ('0000000002', 'issuer', 1, 0, 0, 0, 1)
        , ('0000000003', 'issuer', 3, 2, 2, 0, 0)
        , ('0000000003', 'instrument_text', 3, 2, 2, 1, 0)
    ) v(cik, part, positions, compared, agree, page_only, label_only)
)

, actual_agreement as (
    select cik, part, positions, compared, agree, page_only, label_only from {{ ref('int_text_name_agreement') }}
)

-- the corrected value after name corrections (a status other than read: a correction applied)
, expected_corrected as (
    select * from (values
          ('0000000001', 'c-32', 'issuer', 'Pavo Corp', 'Pavo Corporation', 'correction_applied', true)
        , ('0000000001', 'c-35', 'instrument_text', cast(null as varchar), 'Class A notes', 'correction_applied_page_rule_gives_no_instrument', false)
        , ('0000000001', 'c-36', 'instrument_text', null, 'First lien term loan', 'correction_applied_instrument_withheld', false)
        , ('0000000001', 'c-91', 'issuer', null, 'Gamma Inc', 'correction_applied', false)
        -- final fix wave (ruling 34): positions a correction made published. L11 part B: their printed rows are found after corrections.
        -- c-27 (a correction supplies its fair value): the printed issuer, the label's instrument withheld (no instrument column);
        -- c-91 (an added row): a corrected issuer equal to the printed one, an explicit empty instrument row
        , ('0000000001', 'c-27', 'issuer', 'Sigma Corp', 'Sigma Corp', 'after_corrections_page', null)
        , ('0000000001', 'c-27', 'instrument_text', 'Delayed draw term loan', null, 'after_corrections_withheld', null)
        , ('0000000001', 'c-91', 'instrument_text', null, null, 'after_corrections_no_value', null)
    ) v(cik, context_id, field, value_read, value, reason, differs_from_page)
)

, actual_corrected as (
    select cik, context_id, field, value_read, value, reason, differs_from_page
    from {{ ref('int_name_corrected') }}
    where status <> 'read'
)

-- the models the fixture must exercise have rows
, model_rows as (
    select 'int_label' as model, count(*) as n from {{ ref('int_label') }}
    union all select 'int_label_read', count(*) from {{ ref('int_label_read') }}
    union all select 'int_label_part', count(*) from {{ ref('int_label_part') }}
    union all select 'int_label_outcome', count(*) from {{ ref('int_label_outcome') }}
    union all select 'int_page_name_rule', count(*) from {{ ref('int_page_name_rule') }}
    union all select 'int_page_name_cell', count(*) from {{ ref('int_page_name_cell') }}
    union all select 'int_text_name_read', count(*) from {{ ref('int_text_name_read') }}
    union all select 'int_text_name_held', count(*) from {{ ref('int_text_name_held') }}
    union all select 'int_text_name_withheld', count(*) from {{ ref('int_text_name_withheld') }}
    union all select 'int_text_name_finding', count(*) from {{ ref('int_text_name_finding') }}
    union all select 'int_text_name_agreement', count(*) from {{ ref('int_text_name_agreement') }}
    union all select 'int_text_name_constraint', count(*) from {{ ref('int_text_name_constraint') }}
    union all select 'int_correction_name', count(*) from {{ ref('int_correction_name') }}
    union all select 'int_name_corrected', count(*) from {{ ref('int_name_corrected') }}
    union all select 'int_name_corrected_page_cell', count(*) from {{ ref('int_name_corrected_page_cell') }}
)

-- the rule kinds the fixture must exercise: label_split in three shapes (pattern, cut, head_cut) and label_source in two (cut, columns)
, rule_kind as (
    select 'label_split pattern' as kind, count(*) as n from {{ ref('stg_reading_rule') }}
        where action = 'label_split' and json_extract(parameter, '$.cut') is null and json_extract(parameter, '$.head_cut') is null
    union all select 'label_split cut', count(*) from {{ ref('stg_reading_rule') }}
        where action = 'label_split' and json_extract(parameter, '$.cut') is not null
    union all select 'label_split head_cut', count(*) from {{ ref('stg_reading_rule') }}
        where action = 'label_split' and json_extract(parameter, '$.head_cut') is not null
    union all select 'label_source cut', count(*) from {{ ref('stg_reading_rule') }}
        where action = 'label_source' and json_extract(parameter, '$.cut') is not null
    union all select 'label_source instrument column', count(*) from {{ ref('stg_reading_rule') }}
        where action = 'label_source' and json_extract_string(parameter, '$.instrument_column') is not null
)

select 'label outcome expected, not found or different' as problem, e.cik, e.context_id, e.outcome || ' ' || e.format as detail
from expected_outcome e
anti join actual_outcome a
    on a.cik = e.cik and a.context_id = e.context_id and a.outcome = e.outcome
    and a.unparsed_reason is not distinct from e.unparsed_reason and a.format = e.format
union all
select 'label part expected, not found or different', e.cik, e.context_id, e.part || ' ' || e.level || ' ' || e.text
from expected_part e
anti join actual_part a
    on a.cik = e.cik and a.context_id = e.context_id and a.part = e.part and a.level = e.level and a.text = e.text
union all
select 'label part with no expectation', a.cik, a.context_id, a.part || ' ' || a.level || ' ' || a.text
from actual_part a
anti join expected_part e on e.cik = a.cik and e.context_id = a.context_id and e.part = a.part and e.level = a.level
union all
select 'label decorations expected, not found or different', e.cik, e.context_id, coalesce(e.row_number, e.row_number_held, e.affiliation_text, e.label)
from expected_label e
anti join actual_label a
    on a.cik = e.cik and a.context_id = e.context_id and a.label_filed = e.label_filed and a.label = e.label
    and a.row_number is not distinct from e.row_number and a.row_number_held is not distinct from e.row_number_held
    and a.affiliation_text is not distinct from e.affiliation_text and a.relabelled = e.relabelled
union all
select 'page cell expected, not found or different', e.cik, e.context_id, coalesce(e.issuer_text, e.issuer_reason) || ' | ' || coalesce(e.instrument_text, '-')
from expected_page e
anti join actual_page a
    on a.cik = e.cik and a.context_id = e.context_id
    and a.issuer_text is not distinct from e.issuer_text and a.issuer_origin is not distinct from e.issuer_origin
    and a.issuer_reason is not distinct from e.issuer_reason and a.instrument_text is not distinct from e.instrument_text
    and a.instrument_origin is not distinct from e.instrument_origin and a.instrument_cut is not distinct from e.instrument_cut
    and a.cut_refusal is not distinct from e.cut_refusal and a.cell_instrument_tail is not distinct from e.cell_instrument_tail
    and a.refused_carry_text is not distinct from e.refused_carry_text
    and a.instrument_column = e.instrument_column and a.cut_separator = e.cut_separator
union all
select 'read expected, not found or different', e.cik, e.context_id, e.part || ' ' || e.value
from expected_read e
anti join actual_read a
    on a.cik = e.cik and a.context_id = e.context_id and a.part = e.part and a.value = e.value and a.source = e.source
    and a.grade = e.grade and a.status = e.status and a.difference_kind is not distinct from e.difference_kind
    and a.other_value is not distinct from e.other_value
union all
select 'read with no expectation', a.cik, a.context_id, a.part || ' ' || a.value
from actual_read a
anti join expected_read e on e.cik = a.cik and e.context_id = a.context_id and e.part = a.part
union all
select 'held row expected, not found or different', e.cik, e.context_id, e.constraint_name
from expected_held e
anti join actual_held a
    on a.cik = e.cik and a.context_id = e.context_id and a.constraint_name = e.constraint_name
    and a.difference_kind is not distinct from e.difference_kind and a.reason is not distinct from e.reason
union all
select 'held row with no expectation', a.cik, a.context_id, a.constraint_name
from actual_held a
anti join expected_held e on e.cik = a.cik and e.context_id = a.context_id and e.constraint_name = a.constraint_name
union all
select 'finding expected, not found or different', e.cik, e.constraint_name, cast(e.positions as varchar)
from expected_finding e
anti join actual_finding a on a.cik = e.cik and a.constraint_name = e.constraint_name and a.positions = e.positions
union all
select 'finding with no expectation', a.cik, a.constraint_name, cast(a.positions as varchar)
from actual_finding a
anti join expected_finding e on e.cik = a.cik and e.constraint_name = a.constraint_name
union all
select 'withheld instrument expected, not found or different', e.cik, e.context_id, e.value
from expected_withheld e
anti join actual_withheld a
    on a.cik = e.cik and a.context_id = e.context_id and a.value = e.value and a.cell_tail is not distinct from e.cell_tail
union all
select 'withheld instrument with no expectation', a.cik, a.context_id, a.value
from actual_withheld a
anti join expected_withheld e on e.cik = a.cik and e.context_id = a.context_id
union all
select 'constraint failures expected, not found or different', e.constraint_name, cast(coalesce(a.failures, -1) as varchar), cast(e.failures as varchar)
from expected_constraint e
left join actual_constraint a on a.constraint_name = e.constraint_name
where coalesce(a.failures, -1) <> e.failures
union all
select 'N2: not every published position has an issuer', cast(passes as varchar), cast(evaluated as varchar), '28 expected'
from n2_positions
where passes <> 28 or evaluated <> 28
union all
select 'agreement expected, not found or different', e.cik, e.part, cast(e.agree as varchar) || ' of ' || cast(e.compared as varchar)
from expected_agreement e
anti join actual_agreement a
    on a.cik = e.cik and a.part = e.part and a.positions = e.positions and a.compared = e.compared and a.agree = e.agree
    and a.page_only = e.page_only and a.label_only = e.label_only
union all
select 'agreement with no expectation', a.cik, a.part, cast(a.agree as varchar)
from actual_agreement a
anti join expected_agreement e on e.cik = a.cik and e.part = a.part
union all
select 'corrected name expected, not found or different', e.cik, e.context_id, e.field || ' ' || coalesce(e.value, '(empty)')
from expected_corrected e
anti join actual_corrected a
    on a.cik = e.cik and a.context_id = e.context_id and a.field = e.field and a.value_read is not distinct from e.value_read
    and a.value is not distinct from e.value and a.reason = e.reason and a.differs_from_page is not distinct from e.differs_from_page
union all
select 'corrected name with no expectation', a.cik, a.context_id, a.field || ' ' || coalesce(a.value, '(empty)')
from actual_corrected a
anti join expected_corrected e on e.cik = a.cik and e.context_id = a.context_id and e.field = a.field
union all
select 'model has no rows', model, cast(n as varchar), ''
from model_rows
where n = 0
union all
select 'rule kind not in the fixture', kind, cast(n as varchar), ''
from rule_kind
where n = 0
