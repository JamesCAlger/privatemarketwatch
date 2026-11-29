-- C4: columns of fact_observation (production's fields per published row; used only for the first-look table)
select column_name, data_type from information_schema.columns where table_name = 'fact_observation' order by ordinal_position
