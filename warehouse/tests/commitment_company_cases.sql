-- Footnote statuses slice (spec section 3): the header layouts, the company key and the rows taken. Returns what comes out wrong.
-- r5 is the older layout with a dash for this period: the company has only a prior-period amount, so it is not taken.
with layout_case as (
    select * from (values
          ('h1', 'Investments | Commitment Type | Commitment Expiration Date | Unfunded Commitment | Fair Value', 'by_facility')
        , ('h2', '(in millions) Portfolio Company | Total revolving and delayed draw loan commitments | Less: funded commitments', 'by_company')
        , ('h3', 'Company | Total equity commitments | Less: funded equity commitments', 'by_company')
        , ('h4', 'Portfolio Company | Investment | June 30, 2024 | December 31, 2023', 'two_dates')
        , ('h5', 'Commitments and contingencies (Note 7)', null)
        , ('h6', 'Total Unfunded Commitments | 9,571,446 | (51,923)', null)
    ) t(case_id, header, expected)
)

, key_case as (
    select * from (values
          ('k1', 'AI Titan Parent, Inc. (dba Prometheus Group)', 'ai titan parent inc')
        , ('k2', 'Aardvark Bidco Pty LTD*', 'aardvark bidco pty ltd')
        , ('k3', 'Conair Holdings LLC(3)(8)', 'conair holdings llc')
        , ('k4', 'TIH Insurance Holdings, LLC.', 'tih insurance holdings llc')
    ) t(case_id, name, expected)
)

, loose_case as (
    select * from (values
          ('l1', 'acme holdings inc', 'acmeholdings')
        , ('l2', 'acme inc holdings', 'acmeincholdings')
        , ('l3', 'the acme holdings', 'acmeholdings')
        , ('l4', 'inc llc', null)
        , ('l5', 'acme holdings llc inc', 'acmeholdings')
        , ('l6', 'acme holdings', 'acmeholdings')
        , ('l7', 'bolt holdings llc', 'boltholdings')
    ) t(case_id, name, expected)
)

, row_case as (
    select * from (values
          ('r1', 'by_facility', ['Accordion Partners, LLC', 'Revolver', '9,612'], true)
        , ('r2', 'by_facility', ['Total Unfunded Commitments', '9,571,446'], false)
        , ('r3', 'by_facility', ['First Lien Debt'], false)
        , ('r4', 'two_dates', ['Bamboo US BidCo LLC', 'Revolving loan', '20,128', '-'], true)
        , ('r5', 'two_dates', ['Crewline Buyer, Inc.', 'Revolving loan', '-', '17,226'], false)
        , ('r6', 'two_dates', ['($ in thousands)', 'x', '1'], false)
        , ('r7', 'by_company', ['148.1', '5,731.9'], false)
        , ('r8', 'by_facility', ['Totalmed Holdings, LLC', 'Revolver', '9,612'], true)
        , ('r9', 'by_company', ['Less: funded commitments', '1,200'], false)
        , ('r10', 'by_facility', ['Total', '9,571,446'], false)
        , ('r11', 'by_facility', ['Totals', '9,571,446'], false)
        , ('r12', 'by_company', ['CI', '16,098', '(671)', '15,427'], true)
    ) t(case_id, layout, cells, expected)
)

select case_id, expected, {{ commitment_table_layout('header') }} as got from layout_case
where {{ commitment_table_layout('header') }} is distinct from expected
union all
select case_id, expected, {{ commitment_company_key('name') }} from key_case
where {{ commitment_company_key('name') }} is distinct from expected
union all
select case_id, expected, {{ commitment_company_loose_key('name') }} from loose_case
where {{ commitment_company_loose_key('name') }} is distinct from expected
union all
select case_id, cast(expected as varchar), cast({{ commitment_company_row('layout', 'cells') }} as varchar) from row_case
where {{ commitment_company_row('layout', 'cells') }} is distinct from expected
