{#
  Text slice L task L3 fix round 2: cut the head of a label at the printed headings. rel: a relation with columns head (the
  text a rule's group `head` matched), h1 (the printed level 1 heading text, or null), h0 (the level 0 heading, or null) and
  not_a_name (VARCHAR[], lower case: the words the rule says do not make a company name by themselves, from the rule's
  parameter head_cut.not_a_name; empty where the rule gives none). Other columns are kept. Adds:
    head_h1      the level 1 heading as the label prints it (the cut-off front), null when the head was not cut
    head_h0      the level 0 heading as the label prints it, null where it is not cut off
    head_issuer  what is left: the issuer
    head_reason  null when cut; head_not_cut (the head does not begin with the level 1 heading and a space);
                 head_brand_not_found (a level 0 heading is printed but the text after the level 1 heading does not begin
                 with it: the label says something else there and no cut is guessed)
  The rule, in order:
   1. Level 1 is required: the head begins with it (case ignored) and a space follows.
   2. No level 0 heading: the issuer is the rest after level 1.
   3. A level 0 heading is printed: the rest must begin with it (case ignored). If it does not: head_brand_not_found.
      If it does begin with it but no space or comma follows (the heading ends inside a word), or nothing is left after it
      (the brand is the whole name): no cut of level 0, the issuer is the rest. A comma after the heading is a separator
      ("Brand, Company, LLC").
   4. Otherwise the level 0 text is cut off, but only where what remains can be a whole issuer: it holds at least one word
      that is not in not_a_name (legal forms and generic words). If it does not ("Tronox" then "Finance LLC": the brand is the
      start of the legal name), level 0 stays in the issuer. This is a stated rule that can be wrong on a short real name
      made only of listed words; the words are in the rule row, with cases.
  Case is ignored only in the comparison; the texts returned are the label's own.
  Nothing here reads the page's issuer cell.
#}
{% macro label_head_cut(rel) %}
with s1 as (
    select
        *
        , h1 is not null and h1 <> '' and head is not null and lower(substr(head, 1, length(h1))) = lower(h1)
          and regexp_matches(substr(head, length(h1) + 1), '^\s+\S') as h1_ok
        , ltrim(substr(head, length(h1) + 1)) as rest1
    from {{ rel }}
)

, s2 as (
    select
        *
        , h0 is not null and h0 <> '' as has_h0
        , h0 is not null and h0 <> '' and lower(substr(rest1, 1, length(h0))) = lower(h0) as h0_prefix
        , h0 is not null and h0 <> '' and lower(substr(rest1, 1, length(h0))) = lower(h0)
          and regexp_matches(substr(rest1, length(h0) + 1), '^[\s,]+[^\s,]') as h0_cuttable
        , regexp_replace(substr(rest1, length(h0) + 1), '^[\s,]+', '') as r2
    from s1
)

, s3 as (
    select
        *
        , h0_cuttable and len(list_filter(
              list_filter(string_split_regex(lower(regexp_replace(r2, '[^A-Za-z0-9]+', ' ', 'g')), '\s+'), w -> w <> ''),
              w -> not list_contains(coalesce(not_a_name, []::VARCHAR[]), w))) > 0 as h0_cut
    from s2
)

select
    * exclude (h1_ok, rest1, has_h0, h0_prefix, h0_cuttable, r2, h0_cut)
    , case when h1_ok then substr(head, 1, length(h1)) end as head_h1
    , case when h1_ok and h0_cut then substr(rest1, 1, length(h0)) end as head_h0
    , case when h1_ok and h0_cut then r2
           when h1_ok and (not has_h0 or h0_prefix) then rest1 end as head_issuer
    , case when not h1_ok then 'head_not_cut'
           when has_h0 and not h0_prefix then 'head_brand_not_found' end as head_reason
from s3
{% endmacro %}
