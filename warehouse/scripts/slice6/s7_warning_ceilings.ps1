# Slice 6 S7 (2026-12-15): every data test of a test run with its status, count and the ceiling compiled into its config (error_if,
# warn_if, severity), from the run's run_results.json and the manifest.json of the same run. Writes one CSV of all tests and prints the
# warning tests whose count is not the ceiling in their error_if. (A DuckDB query over the manifest ran out of memory; PowerShell reads
# the 13 MB manifest whole.) Read-only on the two JSON files.
# Usage: .\s7_warning_ceilings.ps1 -RunResults <run_results.json> -Manifest <manifest.json> -Out <all_tests.csv>
param([string]$RunResults, [string]$Manifest, [string]$Out)
$m = Get-Content $Manifest -Raw | ConvertFrom-Json
$rr = Get-Content $RunResults -Raw | ConvertFrom-Json
$all = foreach ($r in $rr.results) {
    $n = $m.nodes.($r.unique_id)
    [pscustomobject]@{
        test = ($r.unique_id -split '\.')[2]; status = $r.status; failures = $r.failures
        error_if = $n.config.error_if; warn_if = $n.config.warn_if; severity = $n.config.severity
        generic = $n.test_metadata.name; file = $n.original_file_path; tags = ($n.config.tags -join ',')
    }
}
$all | Export-Csv -NoTypeInformation $Out
$all | Group-Object status | Select-Object Count, Name | Format-Table | Out-String
$all | Where-Object { $_.status -eq 'warn' } | ForEach-Object {
    $c = if ($_.error_if -match '^>\s*(\d+)$') { [int64]$Matches[1] } else { $null }
    if ($c -ne [int64]$_.failures) { "{0}: count {1}, error_if {2}, severity {3}" -f $_.test, $_.failures, $_.error_if, $_.severity }
}
