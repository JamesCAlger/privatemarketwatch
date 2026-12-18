"""Readings loader: wrapper declarations and row-level fixes flattened into tables dbt reads.

See warehouse/docs/intermediate_spine.md (section 5) and 2026-11-19-slice1-readings-loader-plan.md.
The wrappers read are the new pipeline's own copies, warehouse/wrappers/<cik>.json (owner decision 2026-11-19);
production's wrappers are only hashed, for the drift table. New-style fund rules (Task 5 of slice 2) are the
copy's top-level `reading_rules` list.
The loader copies what the stores say. It does not decide or change any value.
"""
import hashlib

# 2: rule rows gain sel_concept_namespace and sel_concept_local (new-style fund rules, `reading_rules`). Every
# rule_id changes with the column list, since the id hashes every column.
# 3: rule rows gain sel_label_pattern (fund rule position_without_term_fact, slice 2 Task 6). Every rule_id changes again.
# 4: the manifest gains wrapper_copy_sha256 (fund -> SHA-256 of the copy read), checked by dbt at build time (final
# fix wave F1). Tables and rule ids are unchanged.
# 5: wrapper hashes (wrapper_drift.copied/current_sha256, manifest wrapper_copy_sha256) are text hashes, CRLF read as
# LF (store.text_sha256; slice 4 Task 5). Tables other than wrapper_drift and rule ids are unchanged.
# 6: slice 5 Task 2. The two agent stores production applies (data/overrides/agent_b2_corrections and
# agent_investigate_rules, readings_loader/agent_stores.py): value entries become correction rows (kind value, keyed by
# a production row_id; kind add_row, one row per field of an added position), row-selecting rules become rows of the
# new table correction_rule (recorded, not applied). Correction rows gain row_id, add_group_id and source_file, so every
# correction_id changes (the id hashes every column). The manifest gains agent_store_sha256 (text hash of every file
# of a scope fund in the two stores, loaded or skipped) and agent_store_skipped (why a file was not loaded).
# 7: slice 5 Task 4. source_encodings.rate_only_contexts 'adopt_adjacent' is a rule row (rule_class convention, target
# interest_rate, action adopt_adjacent_rate_context) instead of a not_loaded row. Other rows and ids are unchanged.
# 8: text slice R phase 3. A `reading_rules` entry's parameter may be an object, stored as canonical JSON (keys sorted,
# no spaces). Rows and ids of every existing rule are unchanged (their parameters are text).
# 9: text slice L task L2. A new rule kind `label_split` (target and action label_split) in `reading_rules`: a label
# pattern with named parts, its separators, its dates (valid_from required) and its must-match / must-not-match label
# examples (checked here with Python re). The parameter is an object, stored as canonical JSON as in version 8. Rows
# and ids of every existing rule are unchanged.
# 10: text slice L task L4. A new rule kind `label_source` (target and action label_source) in `reading_rules`: for one
# table signature and dates, which printed column holds the issuer, which the instrument (or null, with an optional cut
# of the issuer cell), and the carry rule; cases are checked here. The parameter is an object, stored as canonical
# JSON. Rows and ids of every existing rule are unchanged.
# 11: text slice L task L4 fix round 1. The label_source cut parameter gains occurrence and tail_is_name (the cut reads the cell alone,
# controller ruling 18) and a cut rule's cases gain tail and refusal. Only label_source rule rows change (their parameter, so their ids).
# 12: text slice L task L3 fix round 2 (controller ruling 20). A label_split parameter may hold the optional key head_cut ({not_a_name,
# cases}), allowed only where the rule's parts hold `head`: the head is cut at the printed headings (macro label_head_cut); the loader
# checks the shape of the cases, the dbt test label_head_cut_cases runs them. Only the rule that gains head_cut changes (its parameter, so
# its id).
# 13: text slice L task L3 fix round 3 (controller ruling 22). A label_split parameter may hold the optional key cut ({separator,
# occurrence, instrument_words, tail_is_name}, the same object as the label_source cut, checked by one function); a rule with a cut has
# the parts [issuer] and its cases must show a cut, a refusal for no_instrument_word, one for tail_is_name and one with no separator.
# head_cut cases may carry known_wrong: true (the case asserts a cut known to be wrong). Only the rules that gain a cut change (their
# parameter, so their ids).
# 14: text slice C task C3. A new rule kind `class_text` (target and action class_text) in `reading_rules`: one printed text
# (instrument text or heading) of one fund mapped to category, lien and instrument_type, values checked against the seeds
# class_category, class_lien, class_type; optional under_category condition; states_no_class; dates optional. The parameter is
# an object, stored as canonical JSON. Rows and ids of every existing rule are unchanged.
# Task C3 fix round 1 (still version 14: the kind has no rows outside this branch yet): class_text gains the optional key
# issuer_kind ("" or fund_vehicle, ruling 11), and a lien with no category is refused (ruling 10).
# 15: totals slice task T5. A new rule kind `block_layout` (target and action block_layout) in `reading_rules`: one layout
# fact of one fund's printed schedule that decides which rows belong to a printed total's block (never an amount). The
# parameter is an object with a `layout` (unlabelled_open, label_heading, affiliation_in_class, other_schedule,
# line_member), the fitted filings it was written from (`fitted_from`) and the layout's own keys; stored as canonical
# JSON. Rows and ids of every existing rule are unchanged.
# 16: text slice I task I1. Two new rule kinds in `reading_rules`, each with target and action of its name, valid_from
# required: `industry_heading` (the heading level that carries a fund's industry and the texts at that level that are not
# industries, each with its kind) and `industry_member` (a tagged industry member that names a printed industry by another
# name). Overlap refused: two industry_heading rules of one fund, or two industry_member rules of one fund and member, in
# force at once. The parameter is an object, stored as canonical JSON. Rows and ids of every existing rule are unchanged.
# 17: text slice I task I5. A new rule kind `industry_gics` in `reading_rules` (target and action industry_gics, valid_from
# required): one fund's printed industry text mapped to a GICS sector and industry group, and to a sub-industry only where
# the text names one, with how the row was drafted. Overlap refused: two industry_gics rules of one fund and text key in force
# at once. The parameter is an object, stored as canonical JSON. Rows and ids of every existing rule are unchanged.
# 18: text slice F task F2e. A new rule kind `footnote_status` in `reading_rules` (target and action footnote_status,
# valid_from required): what one wording family of a fund's footnotes says (the statuses it gives, whom it is about), keyed
# on the family's md5, with how the row was drafted. Overlap refused: two footnote_status rules of one fund and family in
# force at once. The parameter is an object, stored as canonical JSON. Rows and ids of every existing rule are unchanged.
# 19: PR #22 review fix. B2 cash replacement is an interest_rate input correction with kind cash, not an independent
# interest_rate_cash observation. Reload readings: the affected correction's field and content-derived id change.
# 20: slice 7. Corrections come from warehouse/corrections, copied once from production's stores. Rows and ids are unchanged.
LOADER_VERSION = "20"

RULE_COLUMNS = [
    "rule_id", "cik", "valid_from", "valid_to", "validity_basis", "sel_accession", "sel_axis",
    "sel_member", "sel_label", "sel_label_pattern", "sel_feature", "sel_concept_namespace", "sel_concept_local",
    "target", "action",
    "parameter", "evidence", "origin", "rule_class", "priority",
]
CORRECTION_COLUMNS = [
    "correction_id", "cik", "report_date", "accession", "context_id", "identifier", "field",
    "value", "value_unit", "expected_value", "kind", "store", "reason", "evidence", "author", "date_added",
    # loader version 6: row_id keys an agent correction to a production holdings row (resolved in slice 5 Task 3);
    # add_group_id groups the add_row corrections of one added position; source_file is the store file, relative to
    # the store (row_corrections.csv, wrappers/<cik>.json, agent_b2_corrections/<dir>/<file>.json, ...).
    "row_id", "add_group_id", "source_file",
]
# A row-selecting rule of an agent store, loaded for the record; no model applies it (slice 5 decision 1).
# predicate_form: sql (production's predicate_sql, written in production's column names) or template (a B2 leaf's
# template, as JSON).
CORRECTION_RULE_COLUMNS = [
    "rule_row_id", "cik", "store", "rule_id", "rule_type", "action", "scope_quarters", "predicate", "predicate_form",
    "evidence", "reason", "source_file",
]
NOT_LOADED_COLUMNS = ["cik", "wrapper_key", "entry", "reason"]
# A fund rule's own label fixtures (reading_rules label_examples_match / label_examples_no_match; slice 2 Task 6).
LABEL_EXAMPLE_COLUMNS = ["rule_id", "cik", "label", "expected_match"]
# Production wrapper against the copy the new pipeline reads: SHA-256 when copied, now, and whether it changed.
WRAPPER_DRIFT_COLUMNS = ["cik", "copied_sha256", "current_sha256", "changed"]


class LoadError(Exception):
    """A store holds something the loader does not understand. Nothing is skipped silently."""


def content_id(row, columns, id_column):
    """First 16 hex characters of the SHA-256 of every column except the id, in column order."""
    h = hashlib.sha256()
    for c in columns:
        if c == id_column:
            continue
        h.update(str(row[c]).encode("utf-8"))
        h.update(b"\x1f")
    return h.hexdigest()[:16]
