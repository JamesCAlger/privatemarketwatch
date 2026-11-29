-- C4: roll-up status per fund and read_by (positions published after corrections)
select cik, read_by, coalesce(rollup_status, '(no category)') rollup_status, issuer_kind_from, count(*) n
from int_text_class_position group by all order by 1, 2, 3, 4
