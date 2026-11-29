-- Text slice L task L2, 2026-11-27: real labels of published positions used as the rules' examples, picked by shape
-- (the first by label order). Read-only.
with l as (
    select l.cik, l.report_date, l.label from int_label l
    join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
)
, s as (
    select 'ares pipe aff' as k, min(label) as label from l where cik = '0001287750' and label like '%|%|%Affiliated Issuer' and label not like '%Non-%'
    union all select 'ares pipe row', min(label) from l where cik = '0001287750' and label like '% | % 2' and report_date = '2026-09-30'
    union all select 'ares pipe aff row', min(label) from l where cik = '0001287750' and label like '% | % 1 | %'
    union all select 'ares pipe equity', min(label) from l where cik = '0001287750' and label like '% | Common stock' and report_date = '2026-06-30'
    union all select 'ares comma stock', min(label) from l where cik = '0001287750' and label like '%, Common stock' and report_date = '2024-06-30'
    union all select 'ares comma count', min(label) from l where cik = '0001287750' and label like '%shares%' and label like '%,%,%' and report_date = '2024-06-30'
    union all select 'bo pipe aff', min(label) from l where cik = '0001812554' and label like '% | % | Non-Affiliated Issuer' and report_date = '2026-03-31'
    union all select 'bo pipe aff num', min(label) from l where cik = '0001812554' and label like '% | % | Non-Affiliated Issuer 1' and report_date = '2026-09-30'
    union all select 'bo pipe plain', min(label) from l where cik = '0001812554' and label like '% | First lien senior secured loan' and report_date = '2025-12-31'
    union all select 'bo pipe mid aff', min(label) from l where cik = '0001812554' and regexp_matches(label, '\| Non-Affiliated Issuer [A-Z]') and report_date = '2026-06-30'
    union all select 'bo comma plain', min(label) from l where cik = '0001812554' and label like '%, First lien senior secured loan' and report_date = '2024-06-30'
    union all select 'bo comma pref', min(label) from l where cik = '0001812554' and label like '%, Series A  Preferred Stock' and report_date = '2024-06-30'
    union all select 'bo comma only', min(label) from l where cik = '0001812554' and label like 'Walker Edison%' and report_date = '2023-03-31'
    union all select 'bo comma 2026', min(label) from l where cik = '0001812554' and label not like '%|%' and report_date = '2026-03-31'
    union all select 'bcred plain', min(label) from l where cik = '0001803498' and label = 'Kaseya, Inc. 2'
    union all select 'bcred dash', min(label) from l where cik = '0001803498' and label = 'Jayhawk Holdings, LP - A-2 Common Units'
    union all select 'bcred aff', min(label) from l where cik = '0001803498' and label = 'CFS Brands, LLC 2 | Non-Affiliated Issuer'
    union all select 'bcred dash aff', min(label) from l where cik = '0001803498' and label like '%- Class A Units | Non-Controlled Affiliated Issuer'
    union all select 'bcred clo', min(label) from l where cik = '0001803498' and label like 'Pikes Peak CLO 3%'
    union all select 'bcred pipe other', min(label) from l where cik = '0001803498' and label like '%|%' and label not like '%ffiliat%'
    union all select 'hps plain', min(label) from l where cik = '0001838126' and label = 'Cobham Holdings Inc. 2'
    union all select 'hps dash', min(label) from l where cik = '0001838126' and label = 'CG Parent Intermediate Holdings, Inc. - Preferred Shares'
    union all select 'hps aff', min(label) from l where cik = '0001838126' and label = 'IXM Holdings, Inc. 1 | Non-Affiliated Issuer'
    union all select 'hps pipe other', min(label) from l where cik = '0001838126' and report_date = '2025-12-31' and length(label) - length(replace(label, '|', '')) = 2 and label not like '%| Non-Affiliated Issuer' and label not like '%| Affiliated Issuer'
    union all select 'apollo marker', min(label) from l where cik = '0001837532' and label like 'Software Avetta Artifact Bidco, Inc. Investment Type First Lien Secured Debt - Delayed Draw%'
    union all select 'apollo split type', min(label) from l where cik = '0001837532' and label like '%Investment PPL Acquisition LLC Type First Lien%'
    union all select 'apollo no marker', min(label) from l where cik = '0001837532' and label like 'Insurance Galway Galway Borrower LLC First Lien Secured Debt - Term Loan%'
    union all select 'apollo equity', min(label) from l where cik = '0001837532' and label like '%Common Equity%' and label not like '%Interest Rate%'
)
select k || ' | ' || coalesce(label, '(none)') as r from s order by k
