-- Slice 6: ledger findings by check after S4/S5.
select "check", count(*) as findings from main.ledger_finding group by all order by 2 desc
