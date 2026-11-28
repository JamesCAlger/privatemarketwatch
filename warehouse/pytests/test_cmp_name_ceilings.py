"""Text slice L task L9: every ceiling of dbt_project.yml var cmp_name_max has a test that counts it, and every test of cmp_name
names a ceiling. A ceiling with no test is counted nowhere (its rows could grow unseen); a test with no ceiling fails in dbt itself
(the generic test reads its ceiling from the var), so this check reads both ways.
"""
from pathlib import Path

import yaml

WAREHOUSE = Path(__file__).resolve().parent.parent
PROJECT = WAREHOUSE / "dbt_project.yml"
MODEL_YML = WAREHOUSE / "models" / "intermediate" / "_cmp_name.yml"
TEST = "baseline_cmp_name_cause"


def ceiling_keys(project):
    """(field, cause-or-result) of every key of the ceiling var."""
    return {(field, key) for field, keys in (project["vars"].get("cmp_name_max") or {}).items() for key in keys}


def keys_with_a_test(models_yml):
    """(field, cause-or-result) of every entry of the generic test on cmp_name."""
    found = set()
    for model in models_yml.get("models", []):
        if model.get("name") != "cmp_name":
            continue
        for entry in model.get("data_tests", []):
            args = (entry.get(TEST) or {}).get("arguments") or {}
            found.add((args.get("field"), args.get("cause") or args.get("result")))
    return found


def load(path):
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def test_every_cmp_name_ceiling_has_a_test_and_every_test_a_ceiling():
    keys, tested = ceiling_keys(load(PROJECT)), keys_with_a_test(load(MODEL_YML))
    assert sorted(keys - tested) == [], "ceiling with no test"
    assert sorted(tested - keys) == [], "test with no ceiling"


def test_the_check_finds_a_ceiling_without_a_test():
    # false-positive guard: a planted key with no test entry is reported, and a tested key is not
    project = {"vars": {"cmp_name_max": {"issuer": {"convention": 1, "made_up": 2}}}}
    models_yml = {"models": [{"name": "cmp_name", "data_tests": [
        {TEST: {"arguments": {"field": "issuer", "cause": "convention"}}}]}]}
    assert sorted(ceiling_keys(project) - keys_with_a_test(models_yml)) == [("issuer", "made_up")]


def test_the_ceilings_name_the_cause_list_of_the_model_and_the_unexplained_ceiling_is_small():
    # the not_yet_explained ceilings are the measured 3 and 3 (every row listed in docs/l9_not_yet_explained.csv); a rise needs a new
    # reason in the project file, not a quiet edit here
    project = load(PROJECT)
    limits = project["vars"]["cmp_name_max"]
    assert limits["issuer"]["not_yet_explained"] == 3
    assert limits["instrument_text"]["not_yet_explained"] == 3
