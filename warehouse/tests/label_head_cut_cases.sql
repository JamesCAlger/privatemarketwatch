-- Text slice L task L3 fix round 2: the head_cut cases of every label_split rule that has them (stg_reading_rule, parameter
-- head_cut.cases, written in the wrapper copy) run through the macro label_head_cut that int_label_read uses, with the rule's
-- own not_a_name words. A case says the head, the two printed headings, the issuer the cut gives (null where no cut is made and
-- the label is left unparsed) and whether the level 0 heading is cut off. Returns every case where the macro gives something
-- else. Ceiling 0. A rule with no head_cut has no cases.
with c as (
    select
        rule_id
        , unnest(from_json(json_extract(parameter, '$.head_cut.cases'),
              '[{"head":"VARCHAR","h1":"VARCHAR","h0":"VARCHAR","issuer":"VARCHAR","h0_cut":"BOOLEAN"}]')) as c
        , from_json(json_extract(parameter, '$.head_cut.not_a_name'), '["VARCHAR"]') as not_a_name
    from {{ ref('stg_reading_rule') }}
    where action = 'label_split' and json_extract(parameter, '$.head_cut') is not null
)
, rel as (
    select rule_id, c.head as head, c.h1 as h1, c.h0 as h0, c.issuer as expected_issuer, c.h0_cut as expected_h0_cut, not_a_name
    from c
)
select g.rule_id, g.head, g.h1, g.h0, g.expected_issuer, g.head_issuer, g.expected_h0_cut, g.head_h0 is not null as h0_cut
from ({{ label_head_cut('rel') }}) g
where g.head_issuer is distinct from g.expected_issuer
   or (g.head_h0 is not null) is distinct from g.expected_h0_cut
