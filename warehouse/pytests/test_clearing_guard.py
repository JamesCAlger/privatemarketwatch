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
    assert guard.check("Write", {"file_path": "../package.json", "content": "{}"}, case, case)


def test_a_package_json_that_links_outside_may_not_be_written(case, monkeypatch):
    target = case.parent / "secret.txt"
    link = case / "package.json"
    try:
        os.symlink(target, link)
    except OSError:
        # Windows without the link privilege: stand in for the link by making realpath resolve package.json to the target
        real = os.path.realpath

        def resolving(p, *args, **kwargs):
            r = real(p, *args, **kwargs)
            return str(target) if os.path.normcase(r) == os.path.normcase(real(link)) else r
        monkeypatch.setattr(guard.os.path, "realpath", resolving)
    assert guard.check("Write", {"file_path": "package.json", "content": "{}"}, case, case)
    assert guard.check("Edit", {"file_path": str(link), "old_string": "a", "new_string": "b"}, case, case)


def test_grep_and_glob_default_to_the_working_folder(case, tmp_path):
    assert guard.check("Grep", {"pattern": "x"}, case, case) is None
    assert guard.check("Grep", {"pattern": "x"}, case, tmp_path)          # working folder outside the case folder
    assert guard.check("Glob", {"pattern": "*.csv"}, case, tmp_path)
    assert guard.check("Glob", {"pattern": "*.csv", "path": str(case)}, case, tmp_path) is None
    assert guard.check("Glob", {"pattern": "*.txt", "path": str(tmp_path)}, case, case)


@pytest.mark.parametrize("pattern", ["..\\*.txt", "sub/../../*", "\\\\server\\share\\*", "~/x", "D:*"])
def test_glob_patterns_that_may_leave_are_refused(case, pattern):
    assert guard.check("Glob", {"pattern": pattern}, case, case)


@pytest.mark.parametrize("tool", ["MultiEdit", "NotebookEdit", "WebSearch", "Agent", "Task", "mcp__x__y", "read"])
def test_any_other_tool_is_refused(case, tool):
    assert guard.check(tool, {"file_path": "rows.csv"}, case, case)


# --- fix round 1 ----------------------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("pattern", ["{C:/Users/*,x}", "{/etc/*,x}", "{\\etc\\*,x}", "x,/etc/*", "{a,b}.csv", "a:b",
                                     "*~", "x/~/y", ".*", "[.][.]/*", "sub/.?/*", "sub/*.*/../x"])
def test_brace_colon_tilde_and_dot_only_glob_patterns_are_refused(case, pattern):
    assert guard.check("Glob", {"pattern": pattern}, case, case)


@pytest.mark.parametrize("pattern", ["**/*.csv", "rows*.csv", "*.json", "**", "*", "sub/**/rows?.csv", "rows[0-9].csv"])
def test_ordinary_glob_patterns_are_still_allowed(case, pattern):
    assert guard.check("Glob", {"pattern": pattern}, case, case) is None


@pytest.mark.parametrize("tool, key", [("Read", "file_path"), ("Grep", "path"), ("Glob", "path"), ("Write", "file_path"),
                                       ("Edit", "file_path")])
@pytest.mark.parametrize("bad", ["..\\secret.txt\x00\\..\\case\\rows.csv", "rows.csv\x00", "rows\n.csv", "rows\x1f.csv",
                                 "package.json\x00", "\x01"])
def test_control_characters_in_a_path_are_refused(case, tool, key, bad):
    tool_input = {key: bad, "pattern": "*"} if tool in ("Grep", "Glob") else {key: bad}
    assert guard.check(tool, tool_input, case, case)


def test_control_characters_in_a_glob_pattern_are_refused(case):
    assert guard.check("Glob", {"pattern": "*.csv\x00../../*"}, case, case)
    assert guard.check("Glob", {"pattern": "*\t.csv"}, case, case)


def test_an_unexpected_error_is_a_refusal(case, monkeypatch):
    def broken(*args, **kwargs):
        raise OSError("disk gone")
    monkeypatch.setattr(guard.os.path, "realpath", broken)
    reason = guard.check("Read", {"file_path": "rows.csv"}, case, case)
    assert reason and "OSError" in reason
    reason = guard.check("Write", {"file_path": "package.json"}, case, case)
    assert reason and "OSError" in reason


@pytest.mark.parametrize("tool", ["Read", "Write"])
@pytest.mark.parametrize("make", [
    lambda c: "\\\\?\\" + str(c / "rows.csv"),            # \\?\C:\...\case\rows.csv: a device path, even pointing inside
    lambda c: "\\\\.\\" + str(c / "rows.csv"),
    lambda c: "//?/" + str(c / "rows.csv").replace("\\", "/"),
    lambda c: "\\\\server\\share\\rows.csv",               # UNC: refused before anything is opened
    lambda c: "//server/share/package.json",
])
def test_device_and_share_paths_are_refused(case, tool, make):
    key = {"file_path": make(case)}
    assert guard.check(tool, key, case, case)


@pytest.mark.parametrize("path", ["C:rows.csv", "c:package.json", "rows.csv:hidden", "rows.csv::$DATA", "C:"])
def test_drive_relative_and_stream_paths_are_refused(case, path):
    assert guard.check("Read", {"file_path": path}, case, case)
    assert guard.check("Write", {"file_path": path}, case, case)


@pytest.mark.parametrize("path", ["rows.csv.", "rows.csv ", "package.json.", "package.json ", "sub./rows.csv", "case /x"])
def test_a_path_part_ending_in_a_dot_or_a_space_is_refused(case, path):
    assert guard.check("Read", {"file_path": path}, case, case)
    assert guard.check("Write", {"file_path": path}, case, case)


def test_a_relative_path_with_dot_parts_inside_is_still_allowed(case):
    (case / "sub").mkdir()
    assert guard.check("Read", {"file_path": "./sub/../rows.csv"}, case, case) is None
    assert guard.check("Write", {"file_path": "./package.json"}, case, case) is None


@pytest.mark.skipif(os.name != "nt", reason="case-insensitive file names are a Windows matter")
def test_a_case_variant_of_an_inside_path_is_allowed(case):
    assert guard.check("Read", {"file_path": str(case / "ROWS.CSV").upper()}, case, case) is None
    assert guard.check("Write", {"file_path": "PACKAGE.JSON"}, case, case) is None
    assert guard.check("Read", {"file_path": str(case.parent / "SECRET.TXT").upper()}, case, case)


def test_an_8_3_short_name_resolves_like_the_long_name(tmp_path):
    if os.name != "nt":
        pytest.skip("8.3 short names are a Windows matter")
    import ctypes
    long_case = tmp_path / "a_long_case_folder_name"
    long_case.mkdir()
    (long_case / "rows.csv").write_text("x", encoding="utf-8")
    long_out = tmp_path / "a_long_outside_folder_name"
    long_out.mkdir()
    (long_out / "secret.txt").write_text("s", encoding="utf-8")
    buf = ctypes.create_unicode_buffer(1024)
    if not ctypes.windll.kernel32.GetShortPathNameW(str(long_case), buf, 1024):
        pytest.skip("no short name on this volume")
    short_case = buf.value
    ctypes.windll.kernel32.GetShortPathNameW(str(long_out), buf, 1024)
    short_out = buf.value
    if os.path.basename(short_case) == long_case.name:
        pytest.skip("8.3 names are turned off on this volume")
    assert guard.check("Read", {"file_path": os.path.join(short_case, "rows.csv")}, long_case, long_case) is None
    assert guard.check("Read", {"file_path": os.path.join(short_out, "secret.txt")}, long_case, long_case)
    assert guard.check("Read", {"file_path": os.path.join(str(long_out), "secret.txt")}, Path(short_case), Path(short_case))


# --- fix round 2 ----------------------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("pattern", ["sub/\\.\\./\\.\\./*", "?\\.", "\\.\\./*.txt", "a\\*", "sub\\*.csv"])
def test_a_backslash_in_a_glob_pattern_is_refused(case, pattern):
    # an engine that reads '\' as an escape turns '\.\.' into a literal '..'; patterns use '/' only
    reason = guard.check("Glob", {"pattern": pattern}, case, case)
    assert reason and "'/'" in reason


def test_a_slash_glob_pattern_is_still_allowed(case):
    assert guard.check("Glob", {"pattern": "sub/*.csv"}, case, case) is None


@pytest.mark.parametrize("glob", ["../*.txt", "{/etc/*,x}", "sub/\\.\\./*", "C:/Users/*", "*\x00", 7])
def test_a_bad_grep_glob_is_refused(case, glob):
    assert guard.check("Grep", {"pattern": "a", "path": str(case), "glob": glob}, case, case)


@pytest.mark.parametrize("glob", ["*.csv", "**/*.json"])
def test_an_ordinary_grep_glob_is_allowed(case, glob):
    assert guard.check("Grep", {"pattern": "a", "path": str(case), "glob": glob}, case, case) is None
