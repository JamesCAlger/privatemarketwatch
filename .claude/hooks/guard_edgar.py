"""Claude Code hook: ask before a shell command that would reach SEC EDGAR.

AGENTS.md rule: no SEC EDGAR downloads unless the user explicitly asks.

PreToolUse on Bash|PowerShell. Returns permissionDecision "ask" (reason shown
to the user) when the command:
  - names an http(s) URL on sec.gov, or mentions sec.gov together with a
    network client (curl, wget, Invoke-WebRequest, requests, urllib, ...);
  - runs a project entry point that downloads from EDGAR (list below, each
    traced to the code that builds an EdgarClient);
  - passes --allow-html-download (bdc_cik_review, interval_source_review).
Searches such as `rg "sec.gov" pipeline/` pass. Cache-only commands
(rebuild_outputs.py, pipeline.main --unified/--validate/--export-frontend/
--returns, diff_outputs.py, pytest) pass silently. There is deliberately no
bypass variable: a headless run that downloads should stop. Fails open on
internal errors (exit 0, no output).

Standard library only. ASCII-only output.
"""

from __future__ import annotations

import json
import re
import sys

# --- sec.gov ----------------------------------------------------------------
URL_RE = re.compile(r"https?://[^\s'\"`]*sec\.gov", re.IGNORECASE)
SEC_RE = re.compile(r"sec\.gov", re.IGNORECASE)
NET_CLIENT_RE = re.compile(
    r"\b(curl|wget|Invoke-WebRequest|iwr|Invoke-RestMethod|irm|Start-BitsTransfer|"
    r"WebClient|requests|urllib|httpx|aiohttp|EdgarClient)\b",
    re.IGNORECASE,
)

# --- project entry points ---------------------------------------------------
SEGMENT_SPLIT_RE = re.compile(r"&&|\|\||[;|\n]")
PY_LAUNCH_RE = re.compile(r"(^|[\s&'\"/\\])(python[0-9.]*|py|uv\s+run)(\.exe)?(\s|$|['\"])", re.IGNORECASE)
FLAG_RE = re.compile(r"(?<![\w-])--([A-Za-z][A-Za-z0-9-]*)")

# pipeline/main.py argparse flags (pipeline/main.py:51-205).
MAIN_FLAGS = {
    "holdings", "ciks", "nport", "nport-xml", "unified", "extract", "validate",
    "validate-rules", "validate-all", "reconcile-full", "rules-category",
    "llm-review", "llm-review-dry-run", "entities", "returns",
    "stable-position-ids", "classify-gics", "gics-web-search", "extract-html",
    "financials", "load-db", "export-frontend", "llm-fund-validation",
    "classify-funds", "tender-offers", "listed-prices",
}
# Flags whose code path calls EDGAR through the EdgarClient built at main.py:552.
MAIN_DOWNLOAD_FLAGS = {
    "holdings",       # main.py:604-616 extract_bdc_holdings(client, ...)
    "ciks",           # main.py:446-448 --ciks implies --holdings
    "nport",          # main.py:623-641 extract_nport_holdings(client, ...)
    "extract-html",   # main.py:647-657; html_extract.py:734-737 downloads uncached HTML
    "financials",     # main.py:713-714 N-CSR index + download; main.py:725 build_fund_financials(client)
    "tender-offers",  # main.py:792-793 SC TO-I index + download
    "listed-prices",  # main.py:815 build_bdc_ticker_map(client) -> SEC company_tickers.json
}

# Scripts / modules that always reach EDGAR (each builds an EdgarClient).
ALWAYS_DOWNLOAD = {
    "download_companyfacts",       # scripts/download_companyfacts.py:50
    "download_missing_bdc_html",   # scripts/download_missing_bdc_html.py:20
    "download_quarter_filings",    # scripts/download_quarter_filings.py:37
    "fetch_missing_html",          # scripts/fetch_missing_html.py:17
    "fetch_missing_xbrl",          # scripts/fetch_missing_xbrl.py:18
    "refresh_entity_names",        # scripts/refresh_entity_names.py:71
    "check_filing_gaps",           # scripts/check_filing_gaps.py:65
    "validate_html_template",      # pipeline/validate_html_template.py:68-76 fetches companyfacts on cache miss
    "batch_validate",              # scripts/batch_validate.py -> validate_cik -> same companyfacts fetch
}


def _script_re(name):
    # scripts/name.py, scripts\name.py, scripts.name, pipeline/name.py, pipeline.name
    return re.compile(r"(scripts|pipeline)[/\\.]" + re.escape(name) + r"(\.py)?\b")


MAIN_RE = _script_re("main")
REFRESH_CF_RE = _script_re("refresh_companyfacts")          # :70-71; --dry-run = no fetches (:118)
CAMPAIGN_RE = _script_re("campaign_source_admissibility")   # extend-index :192, download :271
LEARN_RE = _script_re("learn_template")                     # prepare_cik :310-312
ALWAYS_RES = {name: _script_re(name) for name in ALWAYS_DOWNLOAD}

# scripts/learn_template.py argparse flags (:2518-2553). prepare_cik downloads
# (:309-312); --prepare calls it (:2583), --auto-detect[-all] via auto_detect_cik (:1656).
LEARN_FLAGS = {
    "list", "next", "prepare", "inspect", "filing", "table", "header-row",
    "all-widths", "validate", "validate-only", "accept", "justification",
    "auto-detect", "auto-detect-all", "add-periods", "revalidate-all",
    "fix-next", "fix-done",
}
LEARN_DOWNLOAD_FLAGS = {"prepare", "auto-detect", "auto-detect-all"}


def _flag_hits(flags, known, downloading):
    """argparse accepts unambiguous prefixes (allow_abbrev); be conservative."""
    for flag in flags:
        if flag in known:
            if flag in downloading:
                return flag
            continue
        candidates = [k for k in known if k.startswith(flag)]
        hit = [c for c in candidates if c in downloading]
        if hit:
            return hit[0]
    return None


def _segment_reason(seg):
    if not PY_LAUNCH_RE.search(seg):
        return None
    flags = FLAG_RE.findall(seg)
    if MAIN_RE.search(seg):
        hit = _flag_hits(flags, MAIN_FLAGS, MAIN_DOWNLOAD_FLAGS)
        if hit:
            return "pipeline.main --%s downloads from SEC EDGAR" % hit
    for name, rx in ALWAYS_RES.items():
        if rx.search(seg):
            return "%s fetches from SEC EDGAR" % name
    if REFRESH_CF_RE.search(seg) and "dry-run" not in flags:
        return "refresh_companyfacts fetches companyfacts from SEC EDGAR"
    if CAMPAIGN_RE.search(seg) and re.search(r"\b(download|extend-index)\b", seg):
        return "campaign_source_admissibility download/extend-index calls SEC EDGAR"
    if LEARN_RE.search(seg) and _flag_hits(flags, LEARN_FLAGS, LEARN_DOWNLOAD_FLAGS):
        return "learn_template --prepare/--auto-detect downloads uncached filings"
    return None


def reason_for(command):
    if URL_RE.search(command):
        return "command names a sec.gov URL"
    if SEC_RE.search(command) and NET_CLIENT_RE.search(command):
        return "command mentions sec.gov with a network client"
    if re.search(r"--allow-html-download\b", command):
        return "--allow-html-download permits SEC HTML downloads"
    for seg in SEGMENT_SPLIT_RE.split(command):
        r = _segment_reason(seg)
        if r:
            return r
    return None


def main():
    try:
        raw = sys.stdin.buffer.read().decode("utf-8", errors="replace")
        payload = json.loads(raw)
        if not isinstance(payload, dict):
            return 0
        if payload.get("hook_event_name", "PreToolUse") != "PreToolUse":
            return 0
        command = (payload.get("tool_input") or {}).get("command")
        if not isinstance(command, str) or not command:
            return 0
        why = reason_for(command)
        if not why:
            return 0
        reason = (
            "SEC EDGAR guard (AGENTS.md: no downloads unless the user explicitly "
            "asks): %s. Approve only if you asked for this download." % why
        )
        out = {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "ask",
                "permissionDecisionReason": reason,
            }
        }
        sys.stdout.write(json.dumps(out, ensure_ascii=True))
        sys.stdout.flush()
    except Exception:  # fail open on internal errors
        return 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
