"""Claude Code hook: confirm the branch before the first tracked-file edit.

AGENTS.md rule (owner ruling 2026-11-23): before work that changes tracked
files, tell the owner the branch and the live/merged branch counts and ask
whether the work belongs on this branch.

Wiring (see .claude/settings.json): the same script runs as
  - PreToolUse  on Edit|Write|NotebookEdit: on the first edit in a session to
    a file that is inside a git work tree and not git-ignored, it returns
    permissionDecision "ask" with the branch facts as the reason (the reason
    is shown to the user in the permission prompt). It also drops a pending
    file keyed by tool_use_id.
  - PostToolUse on the same tools: PostToolUse fires only after the tool call
    succeeded, so a pending file for this tool_use_id means the owner approved
    the prompt. The hook then writes the session marker
    .claude/state/branch-confirmed/<session_id>; later edits in the session
    (and its subagents, which share the session_id) pass silently.

Silent pass (exit 0, no output) when: EVERGREEN_BRANCH_CONFIRMED=1 (headless
fleets), the marker exists, the path is not in a git work tree, or the path
is git-ignored (covers scratch/). Fails open: any error exits 0 silently.

Standard library only. ASCII-only output.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys

BYPASS_ENV = "EVERGREEN_BRANCH_CONFIRMED"
STATE_REL = os.path.join(".claude", "state", "branch-confirmed")
GIT_TIMEOUT = 5
SAFE_ID = re.compile(r"[^A-Za-z0-9._-]")


def _git(args, cwd):
    proc = subprocess.run(
        ["git", *args],
        cwd=cwd,
        capture_output=True,
        text=True,
        timeout=GIT_TIMEOUT,
        encoding="utf-8",
        errors="replace",
    )
    return proc.returncode, proc.stdout


def _safe(value):
    return SAFE_ID.sub("_", str(value))[:200]


def _state_dir(toplevel=None):
    """Marker directory. Anchored on CLAUDE_PROJECT_DIR (fixed for the session,
    does not move into worktrees) so the check needs no git call."""
    base = os.environ.get("CLAUDE_PROJECT_DIR") or toplevel
    if not base:
        return None
    return os.path.join(base, STATE_REL)


def _target_path(payload):
    tool_input = payload.get("tool_input") or {}
    path = tool_input.get("file_path") or tool_input.get("notebook_path")
    if not path or not isinstance(path, str):
        return None
    if not os.path.isabs(path):
        path = os.path.join(payload.get("cwd") or os.getcwd(), path)
    return os.path.normpath(path)


def _existing_dir(path):
    d = os.path.dirname(path)
    while d and not os.path.isdir(d):
        parent = os.path.dirname(d)
        if parent == d:
            return None
        d = parent
    return d or None


def _repo_info(path):
    """Return (toplevel, branch, common_dir) or None if not in a work tree."""
    start = _existing_dir(path)
    if not start:
        return None
    rc, out = _git(
        ["rev-parse", "--show-toplevel", "--git-common-dir", "--abbrev-ref", "HEAD"],
        start,
    )
    if rc != 0:
        return None
    lines = out.splitlines()
    if len(lines) < 3:
        return None
    toplevel = os.path.normpath(lines[0])
    common = lines[1]
    if not os.path.isabs(common):
        common = os.path.join(start, common)
    branch = lines[2].strip()
    if branch == "HEAD":
        branch = "(detached HEAD)"
    return toplevel, branch, os.path.normpath(common)


def _inside(path, root):
    try:
        return os.path.commonpath(
            [os.path.normcase(path), os.path.normcase(root)]
        ) == os.path.normcase(root)
    except ValueError:  # different drives
        return False


def _is_ignored(path, toplevel):
    rc, _ = _git(["check-ignore", "-q", "--", path], toplevel)
    return rc == 0


def _branch_facts(toplevel, branch, common_dir):
    rc, out = _git(["for-each-ref", "--format=%(refname:short)", "refs/heads"], toplevel)
    total = len(out.split()) if rc == 0 else None
    rc, out = _git(
        ["for-each-ref", "--merged", "main", "--format=%(refname:short)", "refs/heads"],
        toplevel,
    )
    merged = len(out.split()) if rc == 0 else None
    if total is not None and merged is not None:
        live = str(total - merged)
        merged_s = str(merged)
    else:
        live = merged_s = "unknown (no main branch?)"
    wt_dir = os.path.join(common_dir, "worktrees")
    try:
        worktrees = 1 + sum(
            1 for name in os.listdir(wt_dir) if os.path.isdir(os.path.join(wt_dir, name))
        )
    except OSError:
        worktrees = 1
    return (
        "Branch check (AGENTS.md, owner ruling 2026-11-23): first edit to a tracked "
        "file this session. Checkout: %s on branch '%s'. Branches not merged into "
        "main: %s. Merged into main (incl. main): %s. Worktrees: %d. "
        "Approve only if this work belongs on this branch."
        % (toplevel, branch, live, merged_s, worktrees)
    )


def _emit_ask(reason):
    out = {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": reason,
        }
    }
    sys.stdout.write(json.dumps(out, ensure_ascii=True))
    sys.stdout.flush()


def _pre(payload):
    session = payload.get("session_id")
    if not session:
        return
    state = _state_dir()
    if state and os.path.exists(os.path.join(state, _safe(session))):
        return
    path = _target_path(payload)
    if not path:
        return
    info = _repo_info(path)
    if not info:
        return  # outside any git work tree
    toplevel, branch, common = info
    if not _inside(path, toplevel):
        return
    if _is_ignored(path, toplevel):
        return
    state = state or _state_dir(toplevel)
    tool_use_id = payload.get("tool_use_id")
    if state and tool_use_id:
        pending = os.path.join(state, "pending")
        os.makedirs(pending, exist_ok=True)
        with open(os.path.join(pending, _safe(tool_use_id)), "w", encoding="ascii") as fh:
            fh.write(_safe(session) + "\n")
    _emit_ask(_branch_facts(toplevel, branch, common))


def _post(payload):
    session = payload.get("session_id")
    tool_use_id = payload.get("tool_use_id")
    if not session or not tool_use_id:
        return
    state = _state_dir()
    if not state:
        path = _target_path(payload)
        info = _repo_info(path) if path else None
        if not info:
            return
        state = _state_dir(info[0])
    pending = os.path.join(state, "pending", _safe(tool_use_id))
    if not os.path.exists(pending):
        return  # no prompt was shown for this call: never confirm silently
    os.makedirs(state, exist_ok=True)
    with open(os.path.join(state, _safe(session)), "w", encoding="ascii") as fh:
        fh.write("confirmed via tool_use_id %s\n" % _safe(tool_use_id))
    try:
        os.remove(pending)
    except OSError:
        pass


def main():
    try:
        if os.environ.get(BYPASS_ENV) == "1":
            return 0
        raw = sys.stdin.buffer.read().decode("utf-8", errors="replace")
        payload = json.loads(raw)
        if not isinstance(payload, dict):
            return 0
        event = payload.get("hook_event_name")
        if event == "PreToolUse":
            _pre(payload)
        elif event == "PostToolUse":
            _post(payload)
    except Exception:  # fail open: a broken hook must never block edits
        return 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
