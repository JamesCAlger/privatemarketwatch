-- Text slice C task C3 fix round 1 (item 5): published positions whose instrument text has only conditional class_text rules and
-- none fires under the heading categories above them (int_class_text_conditional_unfired). Ceiling 0, warn: measured 0 on
-- 2026-11-29. A row is a text that states nothing for that position because no condition holds (for example a bare class letter
-- printed outside a structured heading); task C4 lists it with the position's other sources. Warns, never fails: the decision
-- "outside its condition the text states nothing" is the rule's, and the listing is for the owner.
{{ config(severity='warn', warn_if='>0') }}
select * from {{ ref('int_class_text_conditional_unfired') }}
