"""Tests for the Claude Code hooks in .claude/hooks/ (no network, temp git repos only)."""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

import pytest

HOOKS = Path(__file__).resolve().parents[1] / ".claude" / "hooks"
CONFIRM = HOOKS / "confirm_branch.py"
GUARD = HOOKS / "guard_edgar.py"


def run_hook(script, payload, env_extra=None, raw=None):
    env = {k: v for k, v in os.environ.items() if k not in ("EVERGREEN_BRANCH_CONFIRMED", "CLAUDE_PROJECT_DIR")}
    env.update(env_extra or {})
    data = raw if raw is not None else json.dumps(payload).encode("utf-8")
    proc = subprocess.run(
        [sys.executable, str(script)], input=data, capture_output=True, env=env, timeout=30
    )
    return proc.returncode, proc.stdout.decode("ascii"), proc.stderr.decode("utf-8", "replace")


def decision(stdout):
    if not stdout.strip():
        return None
    return json.loads(stdout)["hookSpecificOutput"]["permissionDecision"]


def git(repo, *args):
    subprocess.run(["git", *args], cwd=repo, check=True, capture_output=True)


@pytest.fixture
def repo(tmp_path):
    r = tmp_path / "repo"
    r.mkdir()
    git(r, "init", "-q", "-b", "main")
    git(r, "config", "user.email", "t@example.com")
    git(r, "config", "user.name", "t")
    (r / ".gitignore").write_text("scratch/\n.claude/\n")
    (r / "tracked.py").write_text("x = 1\n")
    git(r, "add", ".")
    git(r, "commit", "-q", "-m", "init")
    git(r, "branch", "merged-one")
    git(r, "checkout", "-q", "-b", "feature")
    (r / "f.txt").write_text("f\n")
    git(r, "add", "f.txt")
    git(r, "commit", "-q", "-m", "feature")
    return r


def edit_payload(path, event="PreToolUse", session="s1", tool_use_id="tu1", cwd=None):
    return {
        "session_id": session,
        "hook_event_name": event,
        "tool_name": "Edit",
        "tool_input": {"file_path": str(path), "old_string": "a", "new_string": "b"},
        "tool_use_id": tool_use_id,
        "cwd": str(cwd or path.parent),
    }


def env_for(repo):
    return {"CLAUDE_PROJECT_DIR": str(repo)}


# --- Hook A: confirm_branch -------------------------------------------------
def test_a_asks_on_tracked_file_without_marker(repo):
    rc, out, _ = run_hook(CONFIRM, edit_payload(repo / "tracked.py"), env_for(repo))
    assert rc == 0
    assert decision(out) == "ask"
    reason = json.loads(out)["hookSpecificOutput"]["permissionDecisionReason"]
    assert "branch 'feature'" in reason
    assert "not merged into main: 1" in reason      # feature
    assert "(incl. main): 2" in reason              # main, merged-one
    assert "Worktrees: 1" in reason
    assert "Approve only if this work belongs on this branch." in reason
    reason.encode("ascii")


def test_a_asks_on_new_file_in_new_dir(repo):
    rc, out, _ = run_hook(CONFIRM, edit_payload(repo / "newdir" / "sub" / "n.py"), env_for(repo))
    assert decision(out) == "ask"


def test_a_relative_path_resolved_against_cwd(repo):
    p = edit_payload(repo / "tracked.py", cwd=repo)
    p["tool_input"]["file_path"] = "tracked.py"
    rc, out, _ = run_hook(CONFIRM, p, env_for(repo))
    assert decision(out) == "ask"


def test_a_post_after_ask_writes_marker_then_silent(repo):
    env = env_for(repo)
    _, out, _ = run_hook(CONFIRM, edit_payload(repo / "tracked.py", tool_use_id="tuA"), env)
    assert decision(out) == "ask"
    rc, out, _ = run_hook(CONFIRM, edit_payload(repo / "tracked.py", "PostToolUse", tool_use_id="tuA"), env)
    assert rc == 0 and out == ""
    assert (repo / ".claude" / "state" / "branch-confirmed" / "s1").exists()
    _, out, _ = run_hook(CONFIRM, edit_payload(repo / "f.txt", tool_use_id="tuB"), env)
    assert out == ""
    # a different session is asked again
    _, out, _ = run_hook(CONFIRM, edit_payload(repo / "f.txt", session="s2", tool_use_id="tuC"), env)
    assert decision(out) == "ask"


def test_a_post_without_prior_ask_does_not_confirm(repo):
    env = env_for(repo)
    # a silent edit (ignored file) followed by PostToolUse must not create the marker
    run_hook(CONFIRM, edit_payload(repo / "scratch" / "x.txt", tool_use_id="tuS"), env)
    run_hook(CONFIRM, edit_payload(repo / "scratch" / "x.txt", "PostToolUse", tool_use_id="tuS"), env)
    assert not (repo / ".claude" / "state" / "branch-confirmed" / "s1").exists()
    _, out, _ = run_hook(CONFIRM, edit_payload(repo / "tracked.py", tool_use_id="tuT"), env)
    assert decision(out) == "ask"


def test_a_silent_with_marker(repo):
    marker = repo / ".claude" / "state" / "branch-confirmed" / "s1"
    marker.parent.mkdir(parents=True)
    marker.write_text("x")
    rc, out, _ = run_hook(CONFIRM, edit_payload(repo / "tracked.py"), env_for(repo))
    assert rc == 0 and out == ""


def test_a_silent_with_env_bypass(repo):
    env = dict(env_for(repo), EVERGREEN_BRANCH_CONFIRMED="1")
    rc, out, _ = run_hook(CONFIRM, edit_payload(repo / "tracked.py"), env)
    assert rc == 0 and out == ""


def test_a_silent_for_ignored_file(repo):
    rc, out, _ = run_hook(CONFIRM, edit_payload(repo / "scratch" / "notes.txt"), env_for(repo))
    assert rc == 0 and out == ""


def test_a_silent_outside_repo(repo, tmp_path):
    outside = tmp_path / "elsewhere" / "file.txt"
    outside.parent.mkdir()
    rc, out, _ = run_hook(CONFIRM, edit_payload(outside), env_for(repo))
    assert rc == 0 and out == ""


def test_a_notebook_path_field(repo):
    p = edit_payload(repo / "nb.ipynb")
    p["tool_name"] = "NotebookEdit"
    p["tool_input"] = {"notebook_path": str(repo / "nb.ipynb"), "new_source": ""}
    _, out, _ = run_hook(CONFIRM, p, env_for(repo))
    assert decision(out) == "ask"


@pytest.mark.parametrize("raw", [b"", b"not json", b"[1, 2]", b"\xff\xfe garbage", b'{"hook_event_name": "PreToolUse"}'])
def test_a_garbage_stdin_fails_open(raw, repo):
    rc, out, _ = run_hook(CONFIRM, None, env_for(repo), raw=raw)
    assert rc == 0 and out == ""


# --- Hook B: guard_edgar ----------------------------------------------------
def shell_payload(cmd, tool="Bash"):
    return {
        "session_id": "s1",
        "hook_event_name": "PreToolUse",
        "tool_name": tool,
        "tool_input": {"command": cmd},
        "tool_use_id": "tu1",
        "cwd": str(Path.cwd()),
    }


ASK_COMMANDS = [
    "curl -s https://www.sec.gov/cgi-bin/browse-edgar?action=getcompany",
    "curl -H 'User-Agent: x' data.sec.gov/submissions/CIK0001287750.json",
    "Invoke-WebRequest -Uri https://www.sec.gov/Archives/edgar/data/1/2.htm -OutFile x.htm",
    "python -m pipeline.main --holdings",
    "python -m pipeline.main --ciks 1418076",
    "python -m pipeline.main --nport",
    "python -m pipeline.main --extract-html",
    "python -m pipeline.main --financials",
    "python -m pipeline.main --tender-offers",
    "python -m pipeline.main --listed-prices",
    "python -m pipeline.main --unified --hold",              # argparse prefix of --holdings
    "python pipeline/main.py --holdings",
    "cd repo && python -m pipeline.main --holdings > scratch/x.log",
    "python scripts/download_companyfacts.py",
    "python scripts/download_missing_bdc_html.py",
    "python scripts/download_quarter_filings.py --quarter 2026-06-30",
    "python scripts/fetch_missing_html.py",
    "python scripts\\fetch_missing_xbrl.py",
    "python scripts/refresh_entity_names.py",
    "python scripts/check_filing_gaps.py",
    "python -m scripts.refresh_companyfacts --quarter 2026-03-31 --cohort",
    "python scripts/campaign_source_admissibility.py download --from-audit a.json",
    "python scripts/campaign_source_admissibility.py extend-index --from-audit a.json",
    "python scripts/learn_template.py --prepare 1234",
    "python scripts/learn_template.py --auto-detect-all",
    "python -m pipeline.validate_html_template --cik 1234",
    "python scripts/batch_validate.py",
    "python -m pipeline.bdc_cik_review --allow-html-download",
]


@pytest.mark.parametrize("cmd", ASK_COMMANDS)
def test_b_asks_on_downloads(cmd):
    rc, out, _ = run_hook(GUARD, shell_payload(cmd))
    assert rc == 0
    assert decision(out) == "ask", cmd


def test_b_asks_for_powershell_tool():
    rc, out, _ = run_hook(GUARD, shell_payload("python -m pipeline.main --holdings", tool="PowerShell"))
    assert decision(out) == "ask"


SILENT_COMMANDS = [
    "python scripts/rebuild_outputs.py --unified",
    "python -m pipeline.main --unified --validate",
    "python -m pipeline.main --export-frontend",
    "python -m pipeline.main --returns",
    "python -m pipeline.main",                                # no flags: FAST mode, no universe step
    "python -m pipeline.main --nport-xml",                    # only used inside --nport
    "python scripts/diff_outputs.py --semantic",
    "pytest tests/test_unified_holdings.py",
    "python -m pytest tests/test_bdc_filings.py -q",
    'rg "sec.gov" pipeline/',
    "git log --grep sec.gov",
    "cat scripts/download_quarter_filings.py",
    "rg download_companyfacts scripts/",
    "python -m scripts.refresh_companyfacts --quarter 2026-03-31 --cohort --dry-run",
    "python scripts/campaign_source_admissibility.py audit --items i.json",
    "python scripts/learn_template.py --inspect 1234",
    "git status",
]


@pytest.mark.parametrize("cmd", SILENT_COMMANDS)
def test_b_silent_on_cache_only(cmd):
    rc, out, _ = run_hook(GUARD, shell_payload(cmd))
    assert rc == 0
    assert out == "", cmd


@pytest.mark.parametrize("raw", [b"", b"not json", b"[]", b'{"tool_input": {"command": 5}}'])
def test_b_garbage_stdin_fails_open(raw):
    rc, out, _ = run_hook(GUARD, None, raw=raw)
    assert rc == 0 and out == ""
