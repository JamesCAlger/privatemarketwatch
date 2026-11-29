-- C4: status counts and agreement share per fund and field, all quarters (read side, published positions)
select cik, field, sum(positions) positions, sum(agree) agree, sum(refined) refined, sum(differ) differ, sum(one_source) one_source
  , sum(no_value) no_value, sum(not_compared) not_compared, sum(compared) compared
  , round(100.0 * (sum(agree) + sum(refined)) / nullif(sum(compared), 0), 2) share_agree
  , round(100.0 * sum(agree) / nullif(sum(compared), 0), 2) share_agree_exact
  , sum(label_agree) label_agree, sum(label_refines) label_refines, sum(label_differ) label_differ
  , sum(source_heading) src_heading, sum(source_cell) src_cell, sum(source_role) src_role, sum(grade_checked) checked
from int_text_class_agreement group by cik, field order by cik, case field when 'category' then 1 when 'lien' then 2 when 'instrument_type' then 3 else 4 end
