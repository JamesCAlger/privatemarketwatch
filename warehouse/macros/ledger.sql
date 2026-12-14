-- Totals slice T8 (2026-11-30): the warehouse ledger (ledger/README.md).

-- The finding models the ledger reads, in ONE place. Adding a finding model is one entry here (one line). Each entry:
--   check        the model's name; it is the ledger's `check` and the prefix of the ledger's finding_id
--   report_date  an expression for the finding's period, or null where a finding spans periods
--   summary      an expression for a short text a person reads (display only; never compared)
--   seen_num     the numeric columns that define the finding's numbers (rendered as exact decimal text)
--   seen_text    the text or date columns that define them (rendered as text)
--   size         (optional; slice 6 S8 for the S5 models, 2026-12-14) true where the model has the columns positions,
--                latest_report_date, fair_value_latest and fair_value_all; model ledger_finding_size reads them. Size is never part
--                of seen or of the id.
--   size_model   (optional; slice 6 S8, 2026-12-15) for the ten sources older than slice 6: the model that holds their size
--                (int_finding_size_older, one row per finding with a size_basis and a size_null_reason). It reads the finding model
--                and its row list; the finding model itself is not changed. Every entry has size or size_model
--                (tests/ledger_finding_size_one_per_finding.sql).
-- Slice 6 (2026-12-15, owner checkpoint 2): the nine S6 check findings and the S5/S10 findings over existing data (unresolved rows,
-- corrections not applied, tag-only statuses) are listed after the S5 entries; all are sized. Their seen: group_id and group_version
-- (the check's condition and thresholds), except concept_set_changed (the change itself: prior date, concepts added and removed),
-- correction_not_applied (the set of corrections: count and md5 of the sorted ids) and status_tag_only (also the md5 of its rows).
-- Slice 6 S5 (2026-12-15, owner ruling 2026-12-14 on industry fills): int_industry_fill_other_filing_finding, sized; seen: group_id,
-- group_version and the md5 of its rows (as status_tag_only).
-- seen is the JSON object of seen_num and seen_text with its keys sorted; it is what a decision stores and compares.
-- tests/ledger_finding_models_listed.sql fails when a model named *_finding is not listed here, or a listed one is gone.
{% macro ledger_finding_sources() %}
{{ return([
  {'check': 'int_block_finding', 'report_date': 'report_date', 'summary': "finding_kind || ': ' || coalesce(printed_label, '(no label)') || coalesce(' | filed ' || cast(cast(filed_value as double) as varchar) || ' sum ' || cast(cast(our_sum as double) as varchar) || ' diff ' || cast(cast(difference as double) as varchar), ' | ' || cast(blocks as varchar) || ' blocks, layout ' || layout_key, '')", 'seen_num': ['filed_value', 'our_sum', 'difference', 'blocks'], 'seen_text': ['first_report_date', 'last_report_date'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_page_total_row_finding', 'report_date': 'report_date', 'summary': "status || ': ' || finding_key || coalesce(' | printed ' || cast(cast(printed_fair_value as double) as varchar), '')", 'seen_num': ['printed_fair_value', 'printed_rows'], 'seen_text': [], 'size_model': 'int_finding_size_older'},
  {'check': 'int_text_name_finding', 'report_date': 'null', 'summary': "constraint_name || ': ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': ['positions'], 'seen_text': ['example'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_name_corrected_finding', 'report_date': 'null', 'summary': "constraint_name || ': ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': ['positions'], 'seen_text': ['example'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_text_class_finding', 'report_date': 'null', 'summary': "constraint_name || ': ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': ['positions'], 'seen_text': ['example'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_text_class_constraint_finding', 'report_date': 'null', 'summary': "constraint_name || ': ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': ['positions'], 'seen_text': ['example'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_text_rate_finding', 'report_date': 'null', 'summary': "constraint_name || ': ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': ['positions'], 'seen_text': ['example'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_industry_finding', 'report_date': 'null', 'summary': "constraint_name || ': ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': ['positions'], 'seen_text': ['example'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_maturity_page_finding', 'report_date': 'null', 'summary': "constraint_name || ': ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': ['positions'], 'seen_text': ['example'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_row_coverage_finding', 'report_date': 'report_date', 'summary': "finding_kind || ': ' || cast(rows as varchar) || ' published rows in no block | fair value ' || cast(cast(fair_value as double) as varchar)", 'seen_num': ['rows', 'fair_value', 'rows_without_value', 'rows_not_placed'], 'seen_text': ['report_date'], 'size_model': 'int_finding_size_older'},
  {'check': 'int_unresolved_value_finding', 'report_date': 'null', 'summary': "field || ' ' || reason_id || ' (' || reason_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['reason_id', 'reason_version'], 'size': true},
  {'check': 'int_owner_rule_pending_finding', 'report_date': 'null', 'summary': "rule_key || ' (owner): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['rule_key', 'rule_definition'], 'size': true},
  {'check': 'int_absent_rate_finding', 'report_date': 'null', 'summary': "field || ' ' || group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_rate_bound_finding', 'report_date': 'null', 'summary': "field || ' ' || group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_page_tag_differs_finding', 'report_date': 'null', 'summary': "field || ' ' || group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_concept_set_changed_finding', 'report_date': 'report_date', 'summary': "'concepts changed against ' || cast(prior_report_date as varchar) || ' (' || group_kind || '): added ' || coalesce(nullif(concepts_added, ''), '-') || ' | removed ' || coalesce(nullif(concepts_removed, ''), '-')", 'seen_num': [], 'seen_text': ['prior_report_date', 'concepts_added', 'concepts_removed'], 'size': true},
  {'check': 'int_rate_legs_finding', 'report_date': 'null', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_negative_value_finding', 'report_date': 'null', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_value_ratio_finding', 'report_date': 'null', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_foreign_unit_finding', 'report_date': 'null', 'summary': "field || ' ' || group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_equity_shares_finding', 'report_date': 'report_date', 'summary': "group_id || ' (' || group_kind || '): ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_past_maturity_accruing_finding', 'report_date': 'null', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_unresolved_row_finding', 'report_date': 'null', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' rows | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_correction_not_applied_finding', 'report_date': 'null', 'summary': "store || ' ' || group_id || ' ' || coalesce(reason, '') || ' (' || group_kind || '): ' || cast(corrections as varchar) || ' corrections, ' || cast(positions as varchar) || ' targets | ' || coalesce(example, '')", 'seen_num': ['corrections'], 'seen_text': ['correction_ids_md5'], 'size': true},
  {'check': 'int_status_tag_only_finding', 'report_date': 'null', 'summary': "group_id || ' by tag only (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version', 'rows_md5'], 'size': true},
  {'check': 'int_industry_fill_other_filing_finding', 'report_date': 'null', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version', 'rows_md5'], 'size': true},
  {'check': 'int_label_unparsed_finding', 'report_date': 'null', 'summary': "group_id || ' ' || unparsed_reason || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
  {'check': 'int_reference_rate_unread_finding', 'report_date': 'null', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version'], 'size': true},
]) }}
{% endmacro %}


-- An exact decimal as text: the number cast to text with trailing zeros after the point removed (21928.5000000000 ->
-- 21928.5, -1010.0000000000 -> -1010). Exact for decimal and integer types; a change of a column's scale does not change
-- the text, so it does not reopen a decision. Null stays null.
{% macro ledger_num(expr) -%}
regexp_replace(regexp_replace(cast({{ expr }} as varchar), '(\.[0-9]*?)0+$', '\1'), '\.$', '')
{%- endmacro %}


-- The seen object of one entry: json_object with its keys in sorted order (DuckDB keeps the argument order), every value
-- text (numbers by ledger_num) or null. Two seen objects are the same when their text is equal.
{% macro ledger_seen(entry) -%}
{%- set parts = [] -%}
{%- for col in entry['seen_num'] -%}{%- do parts.append((col, ledger_num(col))) -%}{%- endfor -%}
{%- for col in entry['seen_text'] -%}{%- do parts.append((col, 'cast(' ~ col ~ ' as varchar)')) -%}{%- endfor -%}
json_object({%- for key, expr in parts | sort -%}'{{ key }}', {{ expr }}{{ ', ' if not loop.last }}{%- endfor -%})
{%- endmacro %}


-- The hash of a decision line: sha256 over its fields in a fixed order joined by the unit separator (chr 31), a missing
-- field as the empty text. The record script computes the same (ledger/record_decision.py, FIELDS); decision_id is it.
{% macro ledger_decision_hash() -%}
sha256(
    coalesce(finding_id, '') || chr(31) || coalesce("check", '') || chr(31) || coalesce(cik, '') || chr(31)
    || coalesce(kind, '') || chr(31) || coalesce(disposition_class, '') || chr(31) || coalesce(fix_ref, '') || chr(31)
    || coalesce(decided_by, '') || chr(31) || coalesce(decided_at_text, '') || chr(31) || coalesce(seen, '') || chr(31)
    || coalesce(evidence, '') || chr(31) || coalesce(reason, '')
)
{%- endmacro %}
