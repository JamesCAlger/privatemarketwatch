-- C0 section 3: reading rules per fund by rule_class (stg_reading_rule), as a pivot of counts, with the number that target class-like fields (target in instrument_type, asset_category, lien_position, category, lien) and the number of rules read by any model for those targets (none is read: the actions label_is_equity and label_is_industry are only validated by seeds/reading_action.csv).
select cik, count(*) rules,
       count(*) filter (where rule_class = 'convention') convention, count(*) filter (where rule_class = 'fund_rule') fund_rule,
       count(*) filter (where rule_class = 'source') as source_rules, count(*) filter (where rule_class = 'vocabulary') as vocabulary_rules,
       count(*) filter (where rule_class = 'scope') as scope_rules, count(*) filter (where rule_class = 'value_test') value_test,
       count(*) filter (where rule_class = 'filing_scoped') filing_scoped,
       count(*) filter (where target in ('instrument_type', 'asset_category', 'lien_position', 'category', 'lien')) class_like_target,
       count(*) filter (where target = 'industry') industry_target
from stg_reading_rule group by cik order by cik
