{#
  Text slice L task L3 fix round 3 (controller ruling 22): cut an issuer text at a separator into issuer and instrument, with a
  guard. rel: a relation with columns txt (the text), cut_separator, cut_occurrence ('first' or 'last'), cut_words (a regular
  expression: an instrument word the tail must hold, case as the expression says) and cut_tail_is_name (a regular expression: a
  tail that matches it ends a company name, so the cut is refused). All four come from a label_split rule's parameter `cut`
  (cut_separator null: the rule has no cut). Other columns are kept. Adds:
    cut_head   the issuer as published: the head when the text is cut (with a moved closing bracket put back, below), the whole text otherwise
    cut_head_slice  the issuer as the text holds it: the head alone when the text is cut, the whole text otherwise. Equal to cut_head
               unless a bracket was moved. int_label_part locates parts in the label with this one.
    cut_tail   the instrument text when it is cut, null otherwise (no separator, an empty part, no instrument word, or the tail
               is a name: the tail then stays in the issuer)
    cut_bracket  ')' when the cut moved a closing bracket from the end of the tail back to the issuer (L11 A1), else null
  The same rule as the page rule's cut (int_page_name_cell) and the loader's _source_cut: split at the first or last occurrence
  of the separator; cut only if head and tail are not empty, the tail holds an instrument word and does not match
  tail_is_name. The words and the tail pattern are one definition in the generator scripts, shared by both rules.
  Bracket guard (L11 A1, owner 2026-11-28): a tail that tail_is_name refuses only because the separator sat inside a bracket is cut
  anyway when ALL hold: the tail ends in ')'; the tail without that bracket holds no bracket at all; the head holds more '(' than ')'
  (the bracket is opened in the head); the tail without the bracket holds an instrument word and does not match tail_is_name (so it
  does not end in a legal form). The bracket then goes back to the issuer ("A (B - Class A Units)" is issuer "A (B)", instrument
  "Class A Units"): the published issuer is not a verbatim slice of the text, and cut_bracket says so. A tail with its bracket not at the
  end, a bracket not opened in the head, a second bracket, no instrument word or a legal-form end stays refused.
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

, s2b as (
    select *
        , case when sp is not null and t like '%)' then trim(left(t, length(t) - 1)) end as t0
    from s2
)

, s2c as (
    select *
        -- the bracket guard: the tail's one bracket is the last character and closes a bracket the head opened
        , t0 is not null and t0 <> '' and h <> ''
          and not contains(t0, '(') and not contains(t0, ')')
          and length(h) - length(replace(h, '(', '')) > length(h) - length(replace(h, ')', ''))
          and regexp_matches(t0, cut_words)
          and not (cut_tail_is_name is not null and regexp_matches(t0, cut_tail_is_name)) as bm
    from s2b
)

, s3 as (
    select *
        , sp is not null and h <> '' and t <> ''
          and ((regexp_matches(t, cut_words) and not (cut_tail_is_name is not null and regexp_matches(t, cut_tail_is_name))) or bm)
          as is_cut
    from s2c
)

select
    * exclude (sp, h, t, t0, bm, is_cut)
    , case when is_cut then h || case when bm then ')' else '' end else txt end as cut_head
    , case when is_cut then h else txt end as cut_head_slice
    , case when is_cut then case when bm then t0 else t end end as cut_tail
    , case when is_cut and bm then ')' end as cut_bracket
from s3
{% endmacro %}
