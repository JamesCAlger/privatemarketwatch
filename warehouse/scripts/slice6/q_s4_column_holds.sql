-- Slice 6 S4 design: the rate_column rules per fund (int_text_rate_rule action rate_column): what each named column
-- holds (column_holds) and its header text, with how many rules. Read-only.
select cik, column_holds, header_text, count(*) as rules
from main.int_text_rate_rule
where action = 'rate_column'
group by all
order by 1, 2, 3
