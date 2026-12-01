-- T9: columns of the models the block bundles read
select 'int_block' as t, column_name, column_type from (describe select * from int_block)
union all select 'int_block_member', column_name, column_type from (describe select * from int_block_member)
union all select 'int_block_check', column_name, column_type from (describe select * from int_block_check)
union all select 'int_block_finding', column_name, column_type from (describe select * from int_block_finding)
union all select 'int_block_seeded_trial', column_name, column_type from (describe select * from int_block_seeded_trial)
