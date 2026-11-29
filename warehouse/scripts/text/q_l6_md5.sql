-- Text slice L task L6: the unit key of a made-up unit, for the dbt unit test of int_text_name_unit_member. Read-only.
select substr(md5(concat_ws('|', 'label_unparsed', '0000000001', 'no_fit', 'rule_a', 'W,W')), 1, 16) as k1,
       substr(md5(concat_ws('|', 'label_unparsed', '0000000001', 'head_not_cut', 'rule_a', '')), 1, 16) as k2,
       regexp_replace(regexp_replace('Acme, Foo First lien loan', '[^,;|&/]+', 'W', 'g'), '(?:[,;|&/]W){2,}', ',W+', 'g') as fam1,
       regexp_replace(regexp_replace('A, B, C, D', '[^,;|&/]+', 'W', 'g'), '(?:[,;|&/]W){2,}', ',W+', 'g') as fam2;
