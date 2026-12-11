"""The model map and the facts it rests on (scripts/model_map.py).

Every model has a description; every intermediate model sits in a folder and states its kind, and the kind fits the
folder; a program outside dbt that names a model is declared on that model (config.meta.outside_readers); published data
is not built from a check, agent or comparison model; and docs/MODEL_MAP.md is what the script would write.
"""
import subprocess
import sys
from pathlib import Path

import pytest

WAREHOUSE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(WAREHOUSE / "scripts"))

import model_map  # noqa: E402


def test_every_model_is_described_placed_and_declares_its_outside_readers():
    assert model_map.problems(model_map.load()) == []


def test_the_committed_map_is_current():
    result = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "model_map.py"), "--check"],
                            cwd=WAREHOUSE, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


def test_a_real_problem_is_reported():
    models = model_map.load()
    name = next(n for n, m in models.items() if m["kind"] == "check")
    reader = next(n for n, m in models.items() if m["kind"] == "pipeline")
    models[reader] = {**models[reader], "reads": models[reader]["reads"] + [name]}
    models[name] = {**models[name], "outside_declared": ["scripts/not_a_file.py"]}
    found = model_map.problems(models)
    assert any(line.startswith(reader) and "must not be built from it" in line for line in found)
    assert any(line.startswith(name) and "outside_readers" in line for line in found)


def test_a_name_inside_a_longer_name_is_not_a_reader():
    # int_label is a whole word in "from int_label" and not in "int_label_read".
    import re
    word = re.compile(r"(?<![A-Za-z0-9_])%s(?![A-Za-z0-9_])" % re.escape("int_label"))
    assert word.search("select * from int_label where x")
    assert not word.search("select * from int_label_read")


@pytest.mark.parametrize("bridge_kind", ["finding", "finding_detail", "ledger"])
def test_published_model_rejects_check_dependency_through_diagnostics(bridge_kind):
    def model(layer, folder, kind, reads):
        return {"layer": layer, "folder": folder, "kind": kind, "reads": reads,
                "description": "Regression fixture", "outside_declared": [], "outside_found": []}

    # Diagnostic models may read checks. Their consumers must not carry those
    # checks back into published data, even when no direct edge names the check.
    models = {
        "rate_check": model("intermediate", "intermediate/checks", "check", []),
        "diagnostic": model(
            "ledger" if bridge_kind == "ledger" else "intermediate",
            "ledger" if bridge_kind == "ledger" else "intermediate/findings",
            None if bridge_kind == "ledger" else bridge_kind, ["rate_check"]),
    }
    assert model_map.problems(models) == [], "A diagnostic reading a check is allowed"

    models["published"] = model("marts", "marts", None, ["diagnostic"])
    found = model_map.problems(models)
    assert any(line.startswith("published") for line in found), (
        f"Published data depends on rate_check through {bridge_kind}, but the guard returned {found}"
    )
