-- Slice 6 S7 (2026-12-15; plan S7, spec 2.5): the config of a PINNED test. A pinned test fails when its count differs from the
-- recorded count in EITHER direction (a ceiling failed only above it). It never warns: warn_if and error_if are the same condition,
-- and dbt checks error_if first. n is the recorded count, read by the caller from its var in dbt_project.yml (baseline_max,
-- cmp_amount_max, ...); the dated reason of every pinned test is in var pin_reason. A pin is a regression guard on a count that is
-- not a ledger finding (a comparison with production, bookkeeping, page or layout parsing, a test held for slice 9, or a test on an
-- intermediate reader that a later reader supersedes). It holds an open item still; it does not settle it.
-- Tags: baseline_ceiling (the CI fixture build leaves the test out: the count is measured on the real data) and pinned
-- (pytests/test_s7_test_treatment.py lists the pinned tests by it).
-- Use: {{ config(**pin_config(var('baseline_max')['<key>'])) }}
{% macro pin_config(n) -%}
{{ return({'severity': 'error', 'warn_if': '!=' ~ n, 'error_if': '!=' ~ n, 'tags': ['baseline_ceiling', 'pinned']}) }}
{%- endmacro %}
