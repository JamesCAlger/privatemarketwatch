-- Slice 6 S1, after the build (2026-12-14): rows of the page-against-tag finding and its detail, and the ledger's finding
-- ids without the new model (expected 313, the same ids as before the build: md5 c404bb5e5627bb49fd729bd04dcd0e44 over
-- the sorted ids, measured on the build of 2026-12-14 11:35 before S1). Read-only.
select 'int_maturity_page_finding rows' as what, cast(count(*) as varchar) as value from main.int_maturity_page_finding
union all
select 'int_maturity_page_differs rows', cast(count(*) as varchar) from main.int_maturity_page_differs
union all
select 'ledger rows of int_maturity_page_finding', cast(count(*) as varchar)
from main.ledger_finding where "check" = 'int_maturity_page_finding'
union all
select 'ledger rows of the other checks', cast(count(*) as varchar)
from main.ledger_finding where "check" <> 'int_maturity_page_finding'
union all
select 'ledger ids md5 of the other checks', md5(string_agg(finding_id, ',' order by finding_id))
from main.ledger_finding where "check" <> 'int_maturity_page_finding'
