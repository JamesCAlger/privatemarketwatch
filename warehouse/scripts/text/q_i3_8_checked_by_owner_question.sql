-- Slice I task I3 part C: published positions graded checked only through an industry_member rule (checked_by member_rule), per
-- fund, split by whether the rule carries an owner_question in docs/i3_industry_members.csv (written by i3_export_sheet.py).
with sheet as (
    select rule_id, coalesce(owner_question, '') <> '' as has_question
    from read_csv('docs/i3_industry_members.csv', types = {'cik': 'VARCHAR', 'owner_question': 'VARCHAR'})
)
select r.cik, coalesce(s.has_question, false) as rule_has_owner_question, count(*) as positions_checked_by_member_rule
from int_industry_read r
left join sheet s on s.rule_id = r.checked_member_rule_id
where r.checked_by = 'member_rule'
group by all
order by 1, 2
