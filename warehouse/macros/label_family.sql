{#
  Text slice L task L6: the shape family of a label core, for grouping the labels no rule reads into units. Every run of characters
  that holds none of the separator characters (dbt var name_family_separators) becomes W, and a run of two or more further separated
  pieces collapses: "Acme, Co, First lien loan" and "Foo, Bar, Baz, Qux" are both W,W+ . No word, no fund and no format is named: the
  separators are a variable, so a change of them is one line in dbt_project.yml. A family only groups; it says nothing about which part
  of a label is the issuer.
#}
{% macro label_family(txt) %}
regexp_replace(regexp_replace({{ txt }}, '[^{{ var("name_family_separators") }}]+', 'W', 'g'), '(?:[{{ var("name_family_separators") }}]W){2,}', ',W+', 'g')
{% endmacro %}
