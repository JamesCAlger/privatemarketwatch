select count(*) as n, count(*) filter (where len(fields_unresolved) > 0) as with_unresolved from int_observation
