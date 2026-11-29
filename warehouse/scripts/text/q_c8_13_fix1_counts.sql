select constraint_name, cik, count(*) filter (where result='pass') pass, count(*) filter (where result='fail') fail, count(*) filter (where result='not_applicable') na,
  count(*) filter (where reason like 'zero_principal%') as zero_principal,
  count(*) filter (where reason like 'equity_with_rate%') as equity_with_rate,
  count(*) filter (where reason like 'debt_without_principal/spread_only%') as spread_only,
  count(*) filter (where reason like 'debt_without_principal/rate_only%') as rate_only,
  count(*) filter (where reason like 'debt_without_principal/rate_and_spread%') as rate_and_spread,
  count(*) filter (where reason like 'debt_without_principal/nothing%') as no_other_fact
from int_text_class_constraint where constraint_name in ('K4','K11','K12') group by all order by 1,2
