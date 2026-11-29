-- C4 fix round 1: where fund names live (for the owner lists)
select table_name, column_name from information_schema.columns
where column_name in ('entity_name', 'fund_name', 'manager_brand', 'name') order by 1
