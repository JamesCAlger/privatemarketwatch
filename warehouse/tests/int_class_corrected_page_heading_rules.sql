-- Text slice C task C4 fix round 1 (controller ruling 22): the positions published only after corrections are read without headings.
-- That is safe only while none of them belongs to a filing whose headings carry a class_text heading rule that states a category or a
-- lien (int_class_corrected_heading_rule lists those). Ceiling 0, warn (measured 0 on 2026-11-29: the 60 belong to filings of two funds
-- whose heading rules state an issuer kind or nothing). When it fires, the headings of these positions must be read
-- (int_position_heading's logic as a macro over a positions relation, option a of the C4 report). Unit test
-- int_class_corrected_heading_rule_cases.
{{ config(severity='warn', warn_if='>0') }}
select * from {{ ref('int_class_corrected_heading_rule') }}
