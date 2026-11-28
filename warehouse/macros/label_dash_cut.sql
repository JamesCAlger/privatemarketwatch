{#
  Text slice L task L3 fix round 3 (controller ruling 22): cut an issuer text at a separator into issuer and instrument, with a
  guard. rel: a relation with columns txt (the text), cut_separator, cut_occurrence ('first' or 'last'), cut_words (a regular
  expression: an instrument word the tail must hold, case as the expression says) and cut_tail_is_name (a regular expression: a
  tail that matches it ends a company name, so the cut is refused). All four come from a label_split rule's parameter `cut`
  (cut_separator null: the rule has no cut). Other columns are kept. Adds:
    cut_head   the issuer: the head when the text is cut, the whole text otherwise
    cut_tail   the instrument text when it is cut, null otherwise (no separator, an empty part, no instrument word, or the tail
               is a name: the tail then stays in the issuer)
  The same rule as the page rule's cut (int_page_name_cell) and the loader's _source_cut: split at the first or last occurrence
  of the separator; cut only if head and tail are not empty, the tail holds an instrument word and does not match
  tail_is_name. The words and the tail pattern are one definition in the generator scripts, shared by both rules.
#}
{% macro label_dash_cut(rel) %}
with s1 as (
    select *, case when cut_separator is not null and contains(txt, cut_separator) then string_split(txt, cut_separator) end as sp
    from {{ rel }}
)

, s2 as (
    select
        *
        , case when sp is null then null
               when cut_occurrence = 'last'
                    then trim(substr(txt, 1, length(txt) - length(sp[len(sp)]) - length(cut_separator)))
               else trim(sp[1]) end as h
        , case when sp is null then null
               when cut_occurrence = 'last' then trim(sp[len(sp)])
               else trim(substr(txt, length(sp[1]) + length(cut_separator) + 1)) end as t
    from s1
)

, s3 as (
    select *
        , sp is not null and h <> '' and t <> '' and regexp_matches(t, cut_words)
          and not (cut_tail_is_name is not null and regexp_matches(t, cut_tail_is_name)) as is_cut
    from s2
)

select
    * exclude (sp, h, t, is_cut)
    , case when is_cut then h else txt end as cut_head
    , case when is_cut then t end as cut_tail
from s3
{% endmacro %}
