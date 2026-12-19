"""The path guard of the investigating agent (slice 7 Part 2, spec 6.1). Called before every tool use; the case folder is the only
place the agent may read, and package.json in it the only file it may write.

    check(tool_name, tool_input, case_dir, cwd) -> None | str       None allows, a text refuses (the reason)

Paths are resolved as Path(cwd, p) and then os.path.realpath (which follows links and junctions), and must lie inside
realpath(case_dir). Bash, PowerShell and every tool not named below are refused outright.
"""
from __future__ import annotations

import os
from pathlib import Path

OUTPUT_FILE = "package.json"
READ_TOOLS = {"Read": "file_path", "Grep": "path", "Glob": "path"}
WRITE_TOOLS = ("Write", "Edit")


def _inside(path: str, case_dir: Path, cwd: Path) -> tuple[bool, str]:
    """(inside the case folder, the resolved path)."""
    resolved = os.path.realpath(Path(cwd, path))
    root = os.path.realpath(case_dir)
    try:
        inside = os.path.commonpath([os.path.normcase(resolved), os.path.normcase(root)]) == os.path.normcase(root)
    except ValueError:  # another drive
        inside = False
    return inside, resolved


def _bad_glob(pattern: str) -> bool:
    """A Glob pattern that could leave the folder: contains '..', or starts with a drive, a slash, a backslash or '~'."""
    if ".." in pattern:
        return True
    p = pattern.replace("\\", "/")
    return p.startswith("/") or (len(p) > 1 and p[1] == ":") or p.startswith("~")


def check(tool_name: str, tool_input: dict, case_dir: Path, cwd: Path) -> str | None:
    """None when the tool use is allowed, else the reason it is refused."""
    if not isinstance(tool_input, dict):
        return "refused: the tool input is not an object"
    if tool_name in READ_TOOLS:
        key = READ_TOOLS[tool_name]
        value = tool_input.get(key)
        if value is None and tool_name in ("Grep", "Glob"):
            value = str(cwd)  # the default is the working folder
        if not isinstance(value, str) or not value:
            return f"refused: {tool_name} needs a text {key}"
        if tool_name == "Glob":
            pattern = tool_input.get("pattern")
            if not isinstance(pattern, str) or _bad_glob(pattern):
                return f"refused: the Glob pattern {pattern!r} may leave the case folder"
        inside, resolved = _inside(value, case_dir, cwd)
        if not inside:
            return f"refused: {resolved} is outside the case folder"
        return None
    if tool_name in WRITE_TOOLS:
        value = tool_input.get("file_path")
        if not isinstance(value, str) or not value:
            return f"refused: {tool_name} needs a text file_path"
        resolved = os.path.realpath(Path(cwd, value))
        # The folder is resolved, the file name is not: a package.json that is itself a link to a file outside resolves elsewhere
        # and is refused.
        allowed = os.path.join(os.path.realpath(case_dir), OUTPUT_FILE)
        if os.path.normcase(resolved) != os.path.normcase(allowed):
            return f"refused: {tool_name} may write only {OUTPUT_FILE} in the case folder, not {resolved}"
        return None
    return f"refused: the tool {tool_name} is not allowed (use Read, Grep, Glob, Write or Edit inside the case folder)"
