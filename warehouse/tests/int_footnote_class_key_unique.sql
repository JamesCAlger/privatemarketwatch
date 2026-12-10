-- Key of int_footnote_class (also fails when two rules are in force for one footnote). Returns the duplicated keys.
select accession, footnote_key, count(*) as n from {{ ref('int_footnote_class') }} group by 1, 2 having count(*) > 1
