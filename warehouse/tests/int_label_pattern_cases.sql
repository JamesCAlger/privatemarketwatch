-- Text slice L task L1: the real patterns of seed label_part_pattern (macro label_parts) on invented labels. Returns
-- every label whose located affiliation text, row number text or row-number position is not the expected one.
-- Ceiling 0: each case is a rule's own fixture. The labels are invented, not filed, except that the shapes are the ones
-- measured (q_l1_aff_segments.sql, q_l1_row_number_shapes.sql, q_l1_row_number_odd.sql).
-- False positives covered (must not be located): a number that is not the end of the label (Octagon Investment
-- Partners 41, Ltd.), a label with no number, a tranche or series designation ending in a digit (Class ER2, Class
-- E1R3, Series B2), a year after a hyphen (CLO 2019-1), a four-digit year, the day of a date after a slash, an
-- affiliation word that is not a segment (a name starting Affiliated Managers, Controlled Environment Systems, a
-- name with the words and no pipe). What the patterns cannot tell: a name that ends in a number (Pikes Peak CLO 3):
-- int_label asks the page (unit test int_label_page_prints_number).
with cases as (
    select * from (values
        -- row number, positives
        ('p01', 'Kaseya, Inc. 2', null, '2')
        , ('p02', 'Kaseya, Inc.2', null, '2')
        , ('p03', 'Idera, Inc.4   ', null, '4')
        , ('p04', 'Acme, First lien senior secured loan2', null, '2')
        , ('p05', 'Acme, First lien senior secured loan 12', null, '12')
        -- row number with the affiliation segment
        , ('a01', 'CFS Brands, LLC 2 | Non-Affiliated Issuer', 'Non-Affiliated Issuer', '2')
        , ('a02', 'Foo | Non-Affiliated Issuer 1', 'Non-Affiliated Issuer', '1')
        , ('a03', 'Foo | Non-Affiliated Issuer First lien senior secured loan 1', 'Non-Affiliated Issuer', '1')
        , ('a04', 'Foo | Non-Affiliated Issuer', 'Non-Affiliated Issuer', null)
        -- affiliation spellings measured on the five funds
        , ('s01', 'A | Affiliated Issuer', 'Affiliated Issuer', null)
        , ('s02', 'A | Controlled Affiliated Issuer', 'Controlled Affiliated Issuer', null)
        , ('s03', 'A | Non-Controlled Affiliated Issuer', 'Non-Controlled Affiliated Issuer', null)
        , ('s04', 'A | Non-controlled/non-affiliated', 'Non-controlled/non-affiliated', null)
        , ('s05', 'A | Controlled Affiliates', 'Controlled Affiliates', null)
        , ('s06', 'A | No-Affiliated Issuer', 'No-Affiliated Issuer', null)
        , ('s07', 'A | Non-Controlled Affiliated User', 'Non-Controlled Affiliated User', null)
        , ('s08', 'A | Controlled/affiliated', 'Controlled/affiliated', null)
        , ('s09', 'A | Non-Controlled Affiliates', 'Non-Controlled Affiliates', null)
        -- false positives: no row number
        , ('n01', 'Octagon Investment Partners 41, Ltd.', null, null)
        , ('n02', 'Plain Name, LLC', null, null)
        , ('n03', 'Apidos CLO XXV - Class ER2', null, null)
        , ('n04', 'Apidos CLO XXV - Class E1R3', null, null)
        , ('n05', 'Acme Holdings Series B2', null, null)
        , ('n06', 'Fort Washington CLO 2019-1', null, null)
        , ('n07', 'Acme Fund 2020', null, null)
        , ('n08', 'Acme Software Interest Rate S+450 Maturity Date 5/1/29', null, null)
        , ('n09', 'Acme 5 Loan', null, null)
        , ('n10', 'Acme Tranche A3', null, null)
        -- false positives: no affiliation segment
        , ('n11', 'Affiliated Managers Group, LLC', null, null)
        , ('n12', 'Acme | Affiliated Managers Group', null, null)
        , ('n13', 'Controlled Environment Systems | First lien senior secured loan', null, null)
        , ('n14', 'Acme Non-Affiliated Issuer', null, null)
        , ('n15', 'Acme | Non-Controlled Industries, Inc.', null, null)
    ) t(id, label, expected_aff, expected_num)
)

, got as (
    {{ label_parts('cases') }}
)

select id, label, expected_aff, affiliation_text, expected_num, row_number_text, row_number_start, row_number_end
from got
where affiliation_text is distinct from expected_aff
   or row_number_text is distinct from expected_num
   -- the position cuts the number out of the label
   or (row_number_text is not null
       and substr(label, row_number_start, row_number_end - row_number_start + 1) is distinct from row_number_text)
   or (affiliation_text is not null
       and substr(label, affiliation_start, affiliation_end - affiliation_start + 1) is distinct from affiliation_text)
