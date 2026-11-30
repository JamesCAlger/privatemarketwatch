-- C10 fix round 1 (ruling 34): the class corrections by field and class_basis (what the read's value rested on) and outcome.
select field_row as field, class_basis, outcome_key, count(*) n from int_correction_class group by all order by 1, 2, 3
