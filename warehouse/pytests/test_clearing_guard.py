import os
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import guard  # noqa: E402


@pytest.fixture
def case(tmp_path):
    c = tmp_path / "case"
    c.mkdir()
    (c / "rows.csv").write_text("x", encoding="utf-8")
    (tmp_path / "secret.txt").write_text("answer", encoding="utf-8")
    return c


def test_reads_inside_the_folder_are_allowed(case):
    assert guard.check("Read", {"file_path": str(case / "rows.csv")}, case, case) is None
    assert guard.check("Read", {"file_path": "rows.csv"}, case, case) is None
    assert guard.check("Grep", {"pattern": "x"}, case, case) is None
    assert guard.check("Glob", {"pattern": "*.csv"}, case, case) is None


@pytest.mark.parametrize("tool, tool_input", [
    ("Read", {"file_path": "../secret.txt"}),
    ("Read", {"file_path": "SECRET"}),
    ("Grep", {"pattern": "answer", "path": ".."}),
    ("Glob", {"pattern": "../*.txt"}),
    ("Glob", {"pattern": "C:/Users/*"}),
    ("Glob", {"pattern": "/etc/*"}),
    ("Write", {"file_path": "rows.csv", "content": "y"}),
    ("Edit", {"file_path": "../secret.txt", "old_string": "a", "new_string": "b"}),
    ("Bash", {"command": "cat ../secret.txt"}),
    ("PowerShell", {"command": "Get-Content ..\\secret.txt"}),
    ("WebFetch", {"url": "https://example.com"}),
    ("Read", {}),
    ("Read", {"file_path": 7}),
])
def test_a_read_or_write_outside_the_folder_is_refused(case, tool, tool_input):
    if tool_input.get("file_path") == "SECRET":
        tool_input = {"file_path": str(case.parent / "secret.txt")}
    assert guard.check(tool, tool_input, case, case)


def test_a_path_on_another_drive_is_refused(case):
    if os.name == "nt":
        other = "Z:\\elsewhere\\x.txt" if not str(case).upper().startswith("Z") else "Y:\\elsewhere\\x.txt"
    else:
        other = "/proc/self/environ"
    assert guard.check("Read", {"file_path": other}, case, case)


def test_a_sibling_folder_with_the_same_prefix_is_refused(case):
    sibling = case.parent / "case_other"
    sibling.mkdir()
    (sibling / "a.txt").write_text("z", encoding="utf-8")
    assert guard.check("Read", {"file_path": str(sibling / "a.txt")}, case, case)


def test_a_link_inside_the_folder_that_points_outside_is_refused(case):
    link = case / "out"
    if os.name == "nt":
        import _winapi
        _winapi.CreateJunction(str(case.parent), str(link))
    else:
        os.symlink(case.parent, link, target_is_directory=True)
    try:
        assert guard.check("Read", {"file_path": str(link / "secret.txt")}, case, case)
        assert guard.check("Grep", {"pattern": "a", "path": str(link)}, case, case)
    finally:
        os.rmdir(link) if os.name == "nt" else os.unlink(link)


def test_the_one_output_file_may_be_written(case):
    assert guard.check("Write", {"file_path": "package.json", "content": "{}"}, case, case) is None
    assert guard.check("Edit", {"file_path": str(case / "package.json"), "old_string": "a", "new_string": "b"}, case, case) is None
    assert guard.check("Write", {"file_path": "sub/package.json", "content": "{}"}, case, case)
