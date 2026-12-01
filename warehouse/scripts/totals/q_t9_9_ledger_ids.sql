-- T9: the 69 not_tied block findings are in ledger_finding as int_block_finding:<finding_id> (the record script's lookup)
select count(*) as findings, count(l.finding_id) as in_ledger
from int_block_finding f left join ledger_finding l on l.finding_id = 'int_block_finding:' || f.finding_id
where f.finding_kind = 'block_not_tied'
