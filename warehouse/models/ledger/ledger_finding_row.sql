-- Slice 7 Part 2 Task 4: the position rows of every ledger finding, one row per (finding_id, accession, context_id). The case folder, the
-- closure gates and the signature test read it (scripts/clearing/facts.py). A finding with no position rows (a block layout, a printed
-- total row, a fund-level concept change, a side observation) has no row here. Rows are restated from the same detail models and keys as
-- the finding models, so a row can only belong to a finding that exists (tests/ledger_finding_row_matches_size.sql).
--
-- Block findings have no rows here either (plan decision 5). Checked 2026-12-18 on the full build: the keys a non-layout block finding
-- carries (cik, report_date, schedule_seq, block_key, accessions) do not identify one block of int_block_check: 18 key groups hold 38
-- blocks (none of them a block of an open finding that day). A join on those keys could list another block's members, so it is not made.
with draft as (
{%- for e in check_draft_sources() %}
    {{ '' if loop.first else 'union all' }}
    select 'int_{{ e.check }}_finding:' || {{ check_draft_finding_id(e.check, 'd') }} as finding_id, 'int_{{ e.check }}_finding' as "check",
        d.cik, d.accession, d.context_id, d.report_date
    from {{ ref('int_' ~ e.check ~ '_detail') }} d
    where d.context_id is not null
{%- endfor %}
)

, reason as (
    select 'int_unresolved_value_finding:' || left(md5('unresolved_value|' || cik || '|' || field || '|' || reason_id), 16),
        'int_unresolved_value_finding', cik, accession, context_id, report_date
    from {{ ref('int_unresolved_value_detail') }}
    union all
    select 'int_owner_rule_pending_finding:' || left(md5('owner_rule_pending|' || cik || '|' || rule_key), 16),
        'int_owner_rule_pending_finding', cik, accession, context_id, report_date
    from {{ ref('int_owner_rule_pending_detail') }}
    union all
    select 'int_absent_rate_finding:' || left(md5('absent_rate|' || cik || '|' || field || '|' || group_id), 16),
        'int_absent_rate_finding', cik, accession, context_id, report_date
    from {{ ref('int_absent_rate_detail') }}
)

, older as (
    select o."check" || ':' || o.finding_id, o."check", s.cik, o.accession, o.context_id, o.report_date
    from {{ ref('int_finding_row_older') }} o
    join {{ ref('int_source_row') }} s on s.accession = o.accession and s.context_id = o.context_id
)

select distinct * from (
    select * from draft union all select * from reason union all select * from older
) t(finding_id, "check", cik, accession, context_id, report_date)
