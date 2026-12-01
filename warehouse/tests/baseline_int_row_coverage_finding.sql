-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build like the other baselines.)
-- Row coverage (2026-12-01): rows_not_in_block findings (int_row_coverage_finding, one per fund and report date where a
-- published position is in no determined block) per fund, beside var row_coverage_findings_max (keyed by cik; a fund
-- with no key has ceiling 0). A row only ABOVE the ceiling, so a WARN means a rise (the pattern of
-- tests/baseline_int_block_not_tied.sql). The findings known are in docs/baseline_totals_2026-11-30.md, section
-- "Row coverage".
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('row_coverage_findings_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select f.cik, count(*) as findings, sum(f.rows) as rows, coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_row_coverage_finding') }} f
left join ceiling ce on ce.cik = f.cik
group by f.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
