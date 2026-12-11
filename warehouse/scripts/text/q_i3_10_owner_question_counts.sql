-- Slice I task I3 part C: industry_member rules in docs/i3_industry_members.csv per owner_question reason (a rule can carry
-- several), and rules with any reason.
with s as (select * from read_csv('docs/i3_industry_members.csv', types = {'cik': 'VARCHAR', 'owner_question': 'VARCHAR'}))
select 'member_word_not_in_target' as reason, count(*) filter (where contains(coalesce(owner_question, ''), 'member_word_not_in_target')) as rules from s
union all select 'member_word_in_other_industry', count(*) filter (where contains(coalesce(owner_question, ''), 'member_word_in_other_industry')) from s
union all select 'member_over_several_industries', count(*) filter (where contains(coalesce(owner_question, ''), 'member_over_several_industries')) from s
union all select 'any', count(*) filter (where coalesce(owner_question, '') <> '') from s
union all select 'all rules', count(*) from s
