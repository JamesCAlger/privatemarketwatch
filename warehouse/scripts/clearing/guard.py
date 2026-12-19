"""The path guard of the investigating agent (slice 7 Part 2, spec 6.1). Called before every tool use; the case folder is the only
place the agent may read, and package.json in it the only file it may write.

    check(tool_name, tool_input, case_dir, cwd) -> None | str       None allows, a text refuses (the reason)

Paths are resolved as Path(cwd, p) and then os.path.realpath (which follows links and junctions), and must lie inside
realpath(case_dir). Bash, PowerShell and every tool not named below are refused outright. The guard fails closed: an unexpected
error inside it is a refusal, never an exception.

Refused before any resolution (so nothing is ever opened on the network or through a device path):
- a control character (\\x00 to \\x1f) anywhere in a path or a Glob pattern;
- a path starting with two slashes or backslashes (UNC shares, \\\\?\\ and \\\\.\\ device paths);
- a ':' anywhere but as a drive letter followed by a slash ('C:foo' is relative to the drive's own working folder; 'a:b' is an
  alternate data stream);
- a path part ending in '.' or ' ' other than '.' and '..' (Windows drops those characters, so the part names another file).
A Glob pattern, and Grep's glob when given, is refused when it holds a backslash (patterns use '/' only; an engine that reads '\\'
as an escape turns '\\.\\.' into '..'), '..', '{', ':' or '~', a '/' right after ',', starts with a slash, or has a part made only
of '.', '*', '?', '[' and ']' that holds a '.' (such a part can match '..').
"""
from __future__ import annotations

import os
import re
from pathlib import Path

OUTPUT_FILE = "package.json"
READ_TOOLS = {"Read": "file_path", "Grep": "path", "Glob": "path"}
WRITE_TOOLS = ("Write", "Edit")
_CONTROL = re.compile(r"[\x00-\x1f]")
_DOT_PART = re.compile(r"^[.*?\[\]]*\.[.*?\[\]]*$")


def _bad_path(path: str) -> str | None:
    """Why the path text is refused before it is resolved, or None."""
    if _CONTROL.search(path):
        return "a control character"
    p = path.replace("\\", "/")
    if p.startswith("//"):
        return "a share or device path"
    colon = p.find(":")
    if colon != -1 and not (colon == 1 and p[0].isalpha() and p[2:3] == "/" and ":" not in p[2:]):
        return "a ':' other than a drive letter followed by a slash"
    for part in p.split("/"):
        if part not in (".", "..") and part[-1:] in (".", " "):
            return "a path part ending in a dot or a space"
    return None


def _inside(path: str, case_dir: Path, cwd: Path) -> tuple[bool, str]:
    """(inside the case folder, the resolved path)."""
    resolved = os.path.realpath(Path(cwd, path))
    root = os.path.realpath(case_dir)
    try:
        inside = os.path.commonpath([os.path.normcase(resolved), os.path.normcase(root)]) == os.path.normcase(root)
    except ValueError:  # another drive
        inside = False
    return inside, resolved


def _glob_problem(pattern) -> str | None:
    """Why a glob pattern (Glob's pattern, Grep's glob) is refused, or None (see the module text)."""
    if not isinstance(pattern, str):
        return "is not text"
    if "\\" in pattern:
        # an engine that reads '\' as an escape turns '\.\.' into a literal '..'
        return "holds a backslash; patterns use '/' only"
    if _CONTROL.search(pattern) or ".." in pattern or any(ch in pattern for ch in "{:~"):
        return "may leave the case folder"
    if pattern.startswith("/") or ",/" in pattern:
        return "may leave the case folder"
    if any(part != "**" and _DOT_PART.match(part) and part != "." for part in pattern.split("/")):
        return "may leave the case folder"
    return None


def _check(tool_name, tool_input, case_dir, cwd) -> str | None:
    if not isinstance(tool_input, dict):
        return "refused: the tool input is not an object"
    if tool_name in READ_TOOLS:
        key = READ_TOOLS[tool_name]
        value = tool_input.get(key)
        if value is None and tool_name in ("Grep", "Glob"):
            value = str(cwd)  # the default is the working folder
        if not isinstance(value, str) or not value:
            return f"refused: {tool_name} needs a text {key}"
        why = _bad_path(value)
        if why:
            return f"refused: the {key} {value!r} holds {why}"
        if tool_name == "Glob":
            pattern = tool_input.get("pattern")
            why = _glob_problem(pattern)
            if why:
                return f"refused: the Glob pattern {pattern!r} {why}"
        if tool_name == "Grep" and "glob" in tool_input:
            pattern = tool_input["glob"]
            why = _glob_problem(pattern)
            if why:
                return f"refused: the Grep glob {pattern!r} {why}"
        inside, resolved = _inside(value, case_dir, cwd)
        if not inside:
            return f"refused: {resolved} is outside the case folder"
        return None
    if tool_name in WRITE_TOOLS:
        value = tool_input.get("file_path")
        if not isinstance(value, str) or not value:
            return f"refused: {tool_name} needs a text file_path"
        why = _bad_path(value)
        if why:
            return f"refused: the file_path {value!r} holds {why}"
        resolved = os.path.realpath(Path(cwd, value))
        # The folder is resolved, the file name is not: a package.json that is itself a link to a file outside resolves elsewhere
        # and is refused.
        allowed = os.path.join(os.path.realpath(case_dir), OUTPUT_FILE)
        if os.path.normcase(resolved) != os.path.normcase(allowed):
            return f"refused: {tool_name} may write only {OUTPUT_FILE} in the case folder, not {resolved}"
        return None
    return f"refused: the tool {tool_name} is not allowed (use Read, Grep, Glob, Write or Edit inside the case folder)"


def check(tool_name: str, tool_input: dict, case_dir: Path, cwd: Path) -> str | None:
    """None when the tool use is allowed, else the reason it is refused. Fails closed."""
    try:
        return _check(tool_name, tool_input, case_dir, cwd)
    except Exception as exc:  # noqa: BLE001 - any error is a refusal, never an allowance
        return f"refused: the guard could not check this use ({type(exc).__name__})"
