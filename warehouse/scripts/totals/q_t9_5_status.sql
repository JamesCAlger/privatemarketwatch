-- T9: the 69 real findings by status and hint
select finding_kind, count(*) n, count(*) filter (where hints = ['none']) hints_none, count(*) filter (where len(hints) > 1) multi
from int_block_finding group by 1
