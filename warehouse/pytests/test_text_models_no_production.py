"""Text slice R fix round 1: no int_text_* model depends, directly or through any chain of models, on production's
holdings (stg_holdings) or on a comparison model (cmp_*). Bundles and checks must be built from the filed layer and the
tags before corrections; the correction models reach stg_holdings, so they are excluded too by this test.

The graph is read from the SQL files, not from a dbt manifest (none is needed): a model depends on every ref('x') in
its file and in every macro of macros/ it calls, recursively. A macro is "called" when its name appears as
"name(" inside a Jinja expression or statement of the file.
"""
import re
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parent.parent
REF = re.compile(r"""ref\(\s*['"]([A-Za-z0-9_]+)['"]\s*\)""")
MACRO_DEF = re.compile(r"""\{%-?\s*macro\s+([A-Za-z0-9_]+)\s*\(""")
JINJA = re.compile(r"\{\{.*?\}\}|\{%.*?%\}", re.S)
CALL = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)\s*\(")
# Text slice L task L8: the name correction models (int_correction_name, int_name_corrected) are downstream of the read, so the read may not
# depend on them either (nor on int_correction_screen, which reads stg_correction's name rows only through them).
# L11 part B: int_name_corrected_page_cell (the page read after corrections) is on the corrected side too.
# Text slice C task C4: the class read after corrections (int_class_corrected_page) and the position model (int_class_position, fix round 1
# ruling 17: renamed from int_text_class_position so that no int_text_ model sits on the corrected side) are on the corrected side too.
# Text slice C task C10: the class correction models (int_correction_class, int_class_corrected), the position model before any class correction
# (int_class_position_read) and the basis class corrections are tested against (int_class_read_basis) are on the corrected side too.
# Text slice I task I6: the industry correction models (int_correction_industry, int_industry_corrected) are on the corrected side too.
FORBIDDEN = re.compile(r"^(stg_holdings|cmp_.*|int_correction_application|int_correction_name|int_name_corrected|int_name_corrected_page_cell"
                       r"|int_class_corrected_page|int_class_position|int_class_value_candidate|int_field_classed"
                       r"|int_correction_class|int_class_corrected|int_class_position_read|int_class_read_basis"
                       r"|int_correction_industry|int_industry_corrected)$")
# Text slice L fix round 1 (ruling 10) and L3 fix round 1: the label models (int_label and the label split models) are covered
# too, though their names do not start int_text_.
EXTRA_COVERED = {"int_label", "int_label_read", "int_label_part", "int_label_outcome", "int_page_name_rule",
                 "int_page_name_cell", "int_text_name_read", "int_text_name_held", "int_text_name_finding",
                 "int_text_name_agreement", "int_text_name_withheld",
                 # text slice L task L6 (their names start int_text_, so they are covered anyway; listed so that a rename cannot drop one)
                 "int_text_name_worklist", "int_text_name_unit_member", "int_text_name_unit_label", "int_text_name_bundle",
                 "int_text_name_proposal_rule", "int_text_name_proposal_case", "int_text_name_proposal_fit",
                 "int_text_name_proposal_page", "int_text_name_proposal_break", "int_text_name_proposal_ladder",
                 "int_text_name_proposal_verdict",
                 # text slice L task L7 (same: covered by their names, listed so that a rename cannot drop one)
                 "int_text_name_word", "int_text_name_constraint"}


def _covered(name):
    return name.startswith("int_text_") or name in EXTRA_COVERED


def _macros():
    """macro name -> body text."""
    bodies = {}
    for path in (WAREHOUSE / "macros").glob("*.sql"):
        text = path.read_text(encoding="utf-8")
        starts = [(m.group(1), m.start()) for m in MACRO_DEF.finditer(text)]
        for i, (name, start) in enumerate(starts):
            end = starts[i + 1][1] if i + 1 < len(starts) else len(text)
            bodies[name] = text[start:end]
    return bodies


def _refs(text, macros, seen=None):
    seen = set() if seen is None else seen
    refs = set(REF.findall(text))
    for block in JINJA.findall(text):
        for name in CALL.findall(block):
            if name in macros and name not in seen:
                seen.add(name)
                refs |= _refs(macros[name], macros, seen)
    return refs


def _graph():
    macros = _macros()
    graph = {}
    for path in (WAREHOUSE / "models").rglob("*.sql"):
        graph[path.stem] = _refs(path.read_text(encoding="utf-8"), macros)
    return graph


def _ancestors(graph, node):
    out, stack = set(), [node]
    while stack:
        for parent in graph.get(stack.pop(), ()):
            if parent not in out:
                out.add(parent)
                stack.append(parent)
    return out


def test_text_models_found():
    graph = _graph()
    assert any(name.startswith("int_text_") for name in graph)
    assert EXTRA_COVERED <= set(graph)


def test_no_text_model_reads_production():
    graph = _graph()
    bad = {}
    for name in sorted(graph):
        if _covered(name):
            hits = sorted(a for a in _ancestors(graph, name) if FORBIDDEN.match(a))
            if hits:
                bad[name] = hits
    assert bad == {}, "int_text_* models depending on production or comparison models: %r" % bad


# DuckDB's file readers by name (a column such as read_failed is not one).
SOURCE_OR_READ = re.compile(
    r"""\bsource\s*\(|\bread_(?:text|blob|csv|csv_auto|parquet|json|json_auto|json_objects|ndjson|xlsx)\s*\(""")


def _macro_texts(text, macros, seen=None):
    """The model's own text plus the bodies of every macro it calls, recursively (fix round 2)."""
    seen = set() if seen is None else seen
    texts = [text]
    for block in JINJA.findall(text):
        for name in CALL.findall(block):
            if name in macros and name not in seen:
                seen.add(name)
                texts += _macro_texts(macros[name], macros, seen)
    return texts


def _source_or_read_hits(text, macros):
    """source() calls and inline file reads (read_text(, read_csv(, read_parquet(, ...) in a model or its macros."""
    hits = set()
    for part in _macro_texts(text, macros):
        hits |= set(m.group(0).strip() for m in SOURCE_OR_READ.finditer(part))
    return sorted(hits)


def test_no_text_model_reads_a_source_or_a_file():
    """Fix round 2: an int_text_* model reads models only: no source() (production or filed tables) and no inline
    read_text / read_csv / read_parquet, directly or through a macro."""
    macros = _macros()
    bad = {}
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        hits = _source_or_read_hits(path.read_text(encoding="utf-8"), macros)
        if hits:
            bad[path.stem] = hits
    assert bad == {}, "int_text_* models reading a source or a file: %r" % bad


def test_source_or_read_detector_finds_planted_violations():
    """Guard: the detector finds a planted source(), an inline read_csv and a read inside a called macro."""
    macros = {"planted_macro": "{% macro planted_macro() %} select * from read_parquet('x.parquet') {% endmacro %}"}
    assert _source_or_read_hits("select * from {{ source('output', 'holdings') }}", macros) == ["source("]
    assert _source_or_read_hits("select * from read_csv('../data/output/x.csv')", macros) == ["read_csv("]
    assert _source_or_read_hits("select 1 from {{ planted_macro() }}", macros) == ["read_parquet("]
    assert _source_or_read_hits("select * from {{ ref('int_text_cell') }}", macros) == []


def test_detector_sees_a_known_dependency():
    """Guard against a detector that sees nothing: cmp_rate reads stg_holdings."""
    graph = _graph()
    assert "stg_holdings" in _ancestors(graph, "cmp_rate")


def test_the_check_catches_a_path_to_production_through_the_label_split_models():
    # a model that gained a path (here through a model in between) to stg_holdings, a cmp_ model or int_correction_application
    graph = {"int_label_part": {"int_label_read"}, "int_label_read": {"int_label", "x"}, "x": {"cmp_amount"}, "int_label_outcome": {"int_label_part"}}
    assert _ancestors(graph, "int_label_outcome") >= {"cmp_amount"}
    assert all(FORBIDDEN.match(n) for n in ("cmp_amount", "stg_holdings", "int_correction_application"))
    assert not FORBIDDEN.match("int_label_read")


LABEL_MODELS = {"int_label", "int_label_read", "int_label_part", "int_label_outcome", "int_text_name_read"}


def test_page_name_cell_does_not_read_the_label():
    """L5 fix round 1 item 2: `checked` is not circular. A value is `checked` where the page's reading equals the label's part; that
    holds only if the page reading cannot see the label. int_page_name_cell has no label model among its ancestors, directly or
    through any chain of models or macros (ruling 18: the page cut reads the cell alone)."""
    graph = _graph()
    assert _ancestors(graph, "int_page_name_cell") & LABEL_MODELS == set()
    assert _ancestors(graph, "int_page_name_rule") & LABEL_MODELS == set()


# Final fix wave (F3): the LABEL side's independence from the page. `checked` means the page's reading equals the label's part; the page
# side cannot see the label (test above). The label side reads page data in exactly three places, each a ruling, and never the page NAME
# models (the printed issuer or instrument):
#   int_label          int_page_position, int_page_cell_column  ruling 11: the own row's text cells, only to keep a trailing number the page
#                                                               prints ("Pikes Peak CLO 3"); int_page_position for the printed row
#   int_label_read     int_position_heading                     ruling 3: the printed headings above the position are the head rule's cut
#                                                               points. So a `checked` issuer of a fund whose labels are cut at headings is
#                                                               not independent of the page: the cut point came from it
#   int_label_outcome  int_page_position                        is_published (the scope of the unparsed ceilings)
#   int_label_part     none
PAGE_PREFIXES = ("int_page_", "int_position_heading")
LABEL_SIDE_ALLOWED = {
    "int_label": {"int_page_position", "int_page_cell_column"},
    "int_label_read": {"int_position_heading"},
    "int_label_outcome": {"int_page_position"},
    "int_label_part": set(),
}


def _is_page(name):
    return name.startswith(PAGE_PREFIXES)


def _label_side_problems(graph):
    """For each label model: a direct parent that is a page model, or that has a page model above it (a model in between), and is not on
    the model's allow-list; and any int_page_name_* model among all its ancestors."""
    label_side = set(LABEL_SIDE_ALLOWED)
    problems = []
    for model, allowed in sorted(LABEL_SIDE_ALLOWED.items()):
        for parent in sorted(graph.get(model, ())):
            if parent in label_side:
                continue
            reaches_page = _is_page(parent) or any(_is_page(a) for a in _ancestors(graph, parent))
            if reaches_page and parent not in allowed:
                problems.append((model, parent))
        for a in sorted(_ancestors(graph, model)):
            if a.startswith("int_page_name_"):
                problems.append((model, a))
    return problems


def test_label_side_reads_the_page_only_where_a_ruling_allows():
    graph = _graph()
    assert set(LABEL_SIDE_ALLOWED) <= set(graph)
    assert _label_side_problems(graph) == []
    # the allow-list is not wider than the code: every allowed page model is really read
    for model, allowed in LABEL_SIDE_ALLOWED.items():
        assert allowed <= graph[model], (model, sorted(allowed - graph[model]))


def test_the_label_side_check_bites():
    # toy graphs: a label model that reads a page name model directly, one that reaches the page through a model in between, and one that
    # reads an allowed page model (no problem); a page name model two steps up is caught too
    toy = {
        "int_label": {"int_page_position", "int_page_cell_column"},
        "int_label_read": {"int_label", "int_position_heading", "int_page_name_cell"},
        "int_label_part": {"int_label_read", "x"},
        "x": {"int_page_cell"},
        "int_label_outcome": {"int_label_part", "int_page_position"},
    }
    found = _label_side_problems(toy)
    assert ("int_label_read", "int_page_name_cell") in found
    assert ("int_label_part", "x") in found
    assert ("int_label_part", "int_page_name_cell") in found  # through int_label_read
    assert not any(m == "int_label" for m, _ in found)
    assert not any(p in ("int_page_position", "int_position_heading", "int_page_cell_column") for _, p in found)


def test_the_independence_check_sees_a_label_dependency():
    # false-positive guard: the name read DOES read both sources, so the detector must find the label models there; and a page model
    # that gained a path to a label model must be caught
    graph = _graph()
    assert {"int_label_part", "int_page_name_cell"} <= _ancestors(graph, "int_text_name_read")
    toy = {"int_page_name_cell": {"x"}, "x": {"int_label_part"}}
    assert _ancestors(toy, "int_page_name_cell") & LABEL_MODELS == {"int_label_part"}


# Text slice L task L6: the name bundle (the text an agent is given) must hold no printed issuer or instrument cell (the acceptance check compares
# the proposal with the page AFTER the proposal) and no production value. The page text of the issuer and the instrument lives in these models and
# in everything that reads them.
PAGE_NAME_MODELS = {"int_page_name_cell", "int_page_name_rule", "int_text_name_read", "int_text_name_held", "int_text_name_finding",
                    "int_text_name_withheld", "int_text_name_agreement", "int_text_name_worklist", "int_text_name_proposal_page",
                    "int_text_name_proposal_verdict", "int_text_name_proposal_ladder", "int_text_name_proposal_rule"}
BUNDLE_MODELS = ("int_text_name_bundle", "int_text_name_unit_label", "int_text_name_unit_member")


def _code_lines(model):
    """The SQL lines of a model that are not comments (a comment may say what the model does not hold)."""
    text = next((WAREHOUSE / "models" / "intermediate").rglob(f"{model}.sql")).read_text(encoding="utf-8")
    return "\n".join(line for line in text.splitlines() if not line.lstrip().startswith("--"))


def test_name_bundle_has_no_page_or_production_column():
    graph = _graph()
    for model in BUNDLE_MODELS:
        ancestors = _ancestors(graph, model)
        assert ancestors & PAGE_NAME_MODELS == set(), (model, sorted(ancestors & PAGE_NAME_MODELS))
        assert not any(FORBIDDEN.match(a) for a in ancestors), model
        # and no column of the printed issuer or instrument is named in its code
        for word in ("issuer_text", "instrument_text", "cell_instrument_tail", "page_value"):
            assert word not in _code_lines(model), (model, word)


def test_the_name_bundle_check_sees_a_page_dependency():
    # false-positive guards. The verdict model DOES read the page (it must), so the detector finds the page models there; a bundle that gained a
    # path to a page model, directly or through a model in between, is caught; and the check is not so wide that the bundle itself fails it today
    graph = _graph()
    assert {"int_page_name_cell"} <= _ancestors(graph, "int_text_name_proposal_page")
    assert _ancestors(graph, "int_text_name_proposal_verdict") & PAGE_NAME_MODELS
    toy = {"int_text_name_bundle": {"x"}, "x": {"int_page_name_cell"}}
    assert _ancestors(toy, "int_text_name_bundle") & PAGE_NAME_MODELS == {"int_page_name_cell"}
    assert "issuer_text" in _code_lines("int_page_name_cell")  # the word detector sees a column of the page model where it is used
    assert "issuer_text" not in _code_lines("int_text_name_bundle")


def test_every_task_l6_model_is_covered():
    models = {p.stem for p in (WAREHOUSE / "models").rglob("int_text_name_*.sql")}
    assert {"int_text_name_worklist", "int_text_name_bundle", "int_text_name_proposal_verdict"} <= models
    assert {m for m in models if m.startswith(("int_text_name_unit", "int_text_name_proposal", "int_text_name_worklist",
                                              "int_text_name_bundle"))} <= EXTRA_COVERED


# Text slice L task L8: the corrected value is a step DOWNSTREAM of the read. The name correction models read the read; the read and the
# models it reads do not read them (the covered-model test above fails on a path in the other direction).
NAME_CORRECTION_MODELS = {"int_correction_name", "int_name_corrected", "int_name_corrected_page_cell"}


def test_name_corrections_are_downstream_of_the_read():
    graph = _graph()
    assert NAME_CORRECTION_MODELS <= set(graph)
    assert "int_text_name_read" in _ancestors(graph, "int_correction_name")
    assert "int_text_name_withheld" in _ancestors(graph, "int_correction_name")
    assert {"int_text_name_read", "int_correction_application"} <= _ancestors(graph, "int_name_corrected")
    # the application takes its name outcomes from the name model, which reads the read
    assert "int_correction_name" in _ancestors(graph, "int_correction_application")
    # and the read has none of them above it
    assert _ancestors(graph, "int_text_name_read") & ({"int_correction_application", "int_correction_screen"} | NAME_CORRECTION_MODELS) == set()


def test_the_downstream_check_sees_a_path_back_into_the_read():
    # false-positive guards: a read that gained the name model above it is caught by the forbidden pattern, and the label models alone
    # (which read stg_correction for the relabels) are not
    assert FORBIDDEN.match("int_correction_name") and FORBIDDEN.match("int_name_corrected")
    assert not FORBIDDEN.match("int_label") and not FORBIDDEN.match("int_text_name_read")
    toy = {"int_text_name_read": {"x"}, "x": {"int_correction_name"}}
    assert _ancestors(toy, "int_text_name_read") & NAME_CORRECTION_MODELS == {"int_correction_name"}


# Text slice L task L9: cmp_name compares the corrected text with production's, so it reads production and sits OUTSIDE the text read. No model
# of the read may depend on it (the FORBIDDEN pattern covers every cmp_ model; this names the new one so that a rename cannot drop it).
def test_cmp_name_is_outside_the_read():
    graph = _graph()
    assert "stg_holdings" in _ancestors(graph, "cmp_name")
    assert not _covered("cmp_name")
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert "cmp_name" not in _ancestors(graph, path.stem), path.stem


def test_a_read_model_that_gained_cmp_name_is_caught():
    # false-positive guard: a covered model with a path to cmp_name must be found; one without a path must not
    toy = {"int_text_name_read": {"x"}, "x": {"cmp_name"}, "int_label": {"stg_filed_fact"}}
    assert "cmp_name" in _ancestors(toy, "int_text_name_read")
    assert "cmp_name" not in _ancestors(toy, "int_label")


# Text slice L task L11 part B: the page read of the positions a correction made published sits AFTER the corrections
# (int_name_corrected_page_cell reads int_row_corrected) and feeds int_name_corrected. The read's page models do not read it, and the page
# read itself has ONE definition (macro page_name_read) that both int_page_name_cell and the new model call.
def test_page_read_after_corrections_is_on_the_corrected_side():
    graph = _graph()
    assert "int_name_corrected_page_cell" in graph
    assert not _covered("int_name_corrected_page_cell")
    assert "int_row_corrected" in _ancestors(graph, "int_name_corrected_page_cell")
    assert "int_name_corrected_page_cell" in _ancestors(graph, "int_name_corrected")
    for model in ("int_page_position", "int_page_name_cell", "int_text_name_read", "int_label_outcome"):
        assert "int_name_corrected_page_cell" not in _ancestors(graph, model), model
        assert "int_row_corrected" not in _ancestors(graph, model), model
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert "int_name_corrected_page_cell" not in _ancestors(graph, path.stem), path.stem


def test_page_read_has_one_definition():
    # both models call the macro; neither holds the cut or carry logic itself
    for model in ("int_page_name_cell", "int_name_corrected_page_cell"):
        code = _code_lines(model)
        assert "page_name_read(" in code, model
        assert "asof left join" not in code, model
        assert "string_split(" not in code, model


def test_the_corrected_side_check_bites():
    # false-positive guards: a read model that gained the new model above it is caught by the forbidden pattern; the read's own page models
    # are not forbidden
    assert FORBIDDEN.match("int_name_corrected_page_cell")
    assert not FORBIDDEN.match("int_page_name_cell") and not FORBIDDEN.match("int_page_position")
    toy = {"int_page_name_cell": {"x"}, "x": {"int_name_corrected_page_cell"}}
    assert "int_name_corrected_page_cell" in _ancestors(toy, "int_page_name_cell")


# Text slice C task C4: the class read. The read models have no path to production or to the corrections (they are covered by their names,
# listed here so that a rename cannot drop one); the after-corrections entry point int_class_corrected_page and the position model sit on
# the corrected side; the read logic has ONE definition (macro class_text_read), called from both entry points.
CLASS_READ_MODELS = {"int_text_class_source", "int_text_class_read", "int_text_class_held", "int_text_class_finding",
                     "int_text_class_agreement", "int_text_class_freshness",  # C5: the freshness listing, read side
                     "int_text_class_constraint", "int_text_class_constraint_finding"}  # C8: the class constraints, read side
CORRECTION_MODELS = {"int_row_corrected", "int_correction_screen", "int_correction_application", "int_class_corrected_page",
                     "int_class_position", "int_class_value_candidate", "int_field_classed",
                     # C10: the class correction models and the read models they sit on
                     "int_correction_class", "int_class_corrected", "int_class_position_read", "int_class_read_basis",
                     # slice 7 task 4: the value a new correction must state it replaces (read by the screen)
                     "int_correction_value_before", "int_correction_value_before_read"} | NAME_CORRECTION_MODELS


def test_class_read_has_no_path_to_production_or_corrections():
    graph = _graph()
    assert CLASS_READ_MODELS <= set(graph)
    for model in sorted(CLASS_READ_MODELS):
        assert _covered(model), model
        ancestors = _ancestors(graph, model)
        assert not any(FORBIDDEN.match(a) for a in ancestors), (model, sorted(a for a in ancestors if FORBIDDEN.match(a)))
        assert ancestors & CORRECTION_MODELS == set(), (model, sorted(ancestors & CORRECTION_MODELS))
    # the read reads the page and the label (it must), so the detector sees those paths
    assert {"int_text_name_read", "int_position_heading", "int_label_part", "int_class_text_rule"} <= _ancestors(graph, "int_text_class_read")


def test_class_corrected_page_is_on_the_corrected_side():
    graph = _graph()
    assert not _covered("int_class_corrected_page")
    assert "int_row_corrected" in _ancestors(graph, "int_class_corrected_page")
    assert "int_name_corrected_page_cell" in _ancestors(graph, "int_class_corrected_page")
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert "int_class_corrected_page" not in _ancestors(graph, path.stem), path.stem
        assert "int_class_position" not in _ancestors(graph, path.stem), path.stem


def test_class_position_is_on_the_corrected_side_without_production():
    # The corrections reach production's holdings (the correction stores are keyed on production rows), so the position model reaches
    # stg_holdings through int_row_corrected and the name corrections (fix round 1: int_name_corrected, for the corrected instrument
    # texts). Nothing else of it may: with the correction models cut out of the
    # graph, stg_holdings, every cmp_ model and every mart are out of reach.
    graph = _graph()
    ancestors = _ancestors(graph, "int_class_position")
    assert {"int_row_corrected", "int_class_corrected_page", "int_text_class_read", "int_class_rollup_resolved"} <= ancestors
    # C10: int_class_position also reads int_correction_class (the issuer-kind correction), which reaches production through the key route
    # (int_correction_screen, int_correction_target)
    cut = {"int_row_corrected", "int_name_corrected_page_cell", "int_name_corrected", "int_correction_class"}
    pruned = {k: (set() if k in cut else v) for k, v in graph.items()}
    reach = _ancestors(pruned, "int_class_position")
    assert "stg_holdings" not in reach
    assert not any(a.startswith(("cmp_", "fact_", "mart_", "dim_")) for a in ancestors), \
        sorted(a for a in ancestors if a.startswith(("cmp_", "fact_", "mart_", "dim_")))


# Text slice C task C9: the class-dependent value candidates and the gated application sit on the corrected side: they read the corrected
# numbers (int_field_corrected) and the class after corrections (int_class_position); no read model reads them, and nothing in them reads a
# comparison model or a mart. Production is reached only through the corrections (int_row_corrected, int_field_corrected and the name
# corrections), as for int_class_position.
CLASS_VALUE_MODELS = ("int_class_value_candidate", "int_field_classed")


def test_class_value_models_are_on_the_corrected_side():
    graph = _graph()
    assert set(CLASS_VALUE_MODELS) <= set(graph)
    for model in CLASS_VALUE_MODELS:
        assert not _covered(model), model
        ancestors = _ancestors(graph, model)
        assert {"int_field_corrected", "int_class_position"} <= ancestors, model
        assert not any(a.startswith(("cmp_", "fact_", "mart_", "dim_")) for a in ancestors), \
            (model, sorted(a for a in ancestors if a.startswith(("cmp_", "fact_", "mart_", "dim_"))))
        cut = {"int_row_corrected", "int_field_corrected", "int_name_corrected_page_cell", "int_name_corrected", "int_correction_class"}
        pruned = {k: (set() if k in cut else v) for k, v in graph.items()}
        assert "stg_holdings" not in _ancestors(pruned, model), model
    assert "int_class_value_candidate" in _ancestors(graph, "int_field_classed")
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        for model in CLASS_VALUE_MODELS:
            assert model not in _ancestors(graph, path.stem), (path.stem, model)


def test_nothing_reads_the_class_value_models_yet():
    # C9: no production-sourced mart and no cmp_ model is switched to int_field_classed; only int_field_classed reads the candidates.
    # Slice 6 S2 (2026-12-14): the warehouse's own observation table reads int_field_classed, the final value after the owner's
    # signed class rules. It is the one reader allowed; a cmp_ model or a production mart reading it still fails here.
    # Slice 6 S10a (2026-12-14): the ledger lists the candidates of the UNSIGNED rule keys as owner findings; int_owner_rule_pending_detail
    # (a finding_detail model, nothing published is built from it) reads the candidates for that and nothing else.
    # Slice 6 (2026-12-15): int_rate_margin_reading_absent reads the candidates to see where the signed R2b set the spread (and that no
    # class candidate sits on the rate fields); it is a reading rule that only int_field_classed reads (test below).
    # Footnote statuses slice (2026-12-17): int_position_commitment_status reads the final cost and fair value of int_field_classed to give the
    # commitment status of a row; only int_observation_field reads it (test_observation_models_read_no_production).
    graph = _graph()
    readers = {m for m, refs in graph.items() if refs & set(CLASS_VALUE_MODELS)}
    assert readers == {"int_field_classed", "int_observation_field", "int_owner_rule_pending_detail",
                       "int_position_commitment_status", "int_rate_margin_reading_absent"}, sorted(readers)
    assert "int_field_classed" not in graph["int_rate_margin_reading_absent"]


def test_the_class_value_check_bites():
    # false-positive guards: a read model that gained a candidate model above it is caught; a candidate model is not covered by name
    assert FORBIDDEN.match("int_class_value_candidate") and FORBIDDEN.match("int_field_classed")
    toy = {"int_text_class_read": {"x"}, "x": {"int_field_classed"}}
    assert "int_field_classed" in _ancestors(toy, "int_text_class_read")
    assert not _covered("int_field_classed")


def test_class_read_has_one_definition():
    for model in ("int_text_class_read", "int_class_corrected_page"):
        code = _code_lines(model)
        assert "class_text_read(" in code, model
        # neither model holds the resolution itself
        for word in ("refined", "takes_lien", "is_lead", "c_parent"):
            assert word not in code, (model, word)
    assert "class_text_sources(" in _code_lines("int_text_class_source")


def test_the_class_checks_bite():
    # false-positive guards: a read model that gained the corrected entry point (directly or through a model in between) is caught; the
    # position model is exempt from the covered set by name only
    assert FORBIDDEN.match("int_class_corrected_page")
    assert not FORBIDDEN.match("int_text_class_read")
    toy = {"int_text_class_read": {"x"}, "x": {"int_class_corrected_page"}}
    assert "int_class_corrected_page" in _ancestors(toy, "int_text_class_read")
    assert not _covered("int_class_position") and _covered("int_text_class_held")
    assert FORBIDDEN.match("int_class_position")


# Text slice C task C10: the class corrections. int_correction_class tests each class correction against the rolled-up value of the read and
# int_correction_application takes its outcomes from it. The lineage has no cycle: int_class_corrected_page reads int_name_corrected, which
# reads int_correction_application, which reads int_correction_class; so int_correction_class reads int_class_read_basis (the read before any
# name correction), never int_class_position_read, int_class_position or int_class_corrected. int_class_position reads int_correction_class
# (the issuer-kind correction); int_class_corrected reads int_class_position, int_class_position_read and int_correction_class. The class
# read models (int_text_class_*) have no path to any of them (test_class_read_has_no_path_to_production_or_corrections above).
CLASS_CORRECTION_MODELS = ("int_class_read_basis", "int_correction_class", "int_class_position_read", "int_class_position", "int_class_corrected")


def test_class_correction_models_have_no_cycle():
    graph = _graph()
    assert set(CLASS_CORRECTION_MODELS) <= set(graph)
    for model in CLASS_CORRECTION_MODELS:
        assert not _covered(model), model
        assert model not in _ancestors(graph, model), model
    assert "int_correction_class" in _ancestors(graph, "int_correction_application")
    below = _ancestors(graph, "int_correction_class")
    assert "int_class_read_basis" in below
    for above in ("int_class_position_read", "int_class_position", "int_class_corrected", "int_class_corrected_page", "int_name_corrected",
                  "int_correction_application"):
        assert above not in below, above
    assert "int_correction_class" in _ancestors(graph, "int_class_position")
    assert {"int_class_position", "int_class_position_read", "int_correction_class"} <= _ancestors(graph, "int_class_corrected")
    # the position model before any class correction reads no class correction model itself (it is below int_correction_class only through
    # int_class_corrected_page, int_name_corrected and int_correction_application, which is how the application takes the class outcomes)
    assert not ({"int_correction_class", "int_class_position", "int_class_corrected"} & graph["int_class_position_read"])
    assert not ({"int_class_position", "int_class_corrected"} & _ancestors(graph, "int_class_position_read"))


def test_class_read_models_have_no_path_to_the_class_corrections():
    graph = _graph()
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        ancestors = _ancestors(graph, path.stem)
        for model in CLASS_CORRECTION_MODELS:
            assert model not in ancestors, (path.stem, model)


def test_the_class_correction_check_bites():
    # false-positive guards: a read model that gained a class correction model (directly or through one in between) is caught; the class read
    # itself and the seeds the class corrections read are not forbidden
    for model in CLASS_CORRECTION_MODELS:
        assert FORBIDDEN.match(model), model
    assert not FORBIDDEN.match("int_text_class_read") and not FORBIDDEN.match("class_issuer_category")
    toy = {"int_text_class_read": {"x"}, "x": {"int_correction_class"}}
    assert "int_correction_class" in _ancestors(toy, "int_text_class_read")
    # a cycle would be seen: int_correction_class reading int_class_position_read would put it below int_class_corrected_page's reader
    cyc = {"int_correction_class": {"int_class_position_read"}, "int_class_position_read": {"int_class_corrected_page"},
           "int_class_corrected_page": {"int_name_corrected"}, "int_name_corrected": {"int_correction_application"},
           "int_correction_application": {"int_correction_class"}}
    assert "int_correction_class" in _ancestors(cyc, "int_correction_class")


# Totals slice T11: cmp_block lays production's fair values on the printed blocks. It reads production (through cmp_row_set), so no model
# outside the comparison side (a cmp_ model) may read it, directly or through a chain; the marts and the ledger never see production's
# block sums.
def _readers_outside_cmp(graph, model):
    return sorted(name for name in graph if not name.startswith("cmp_") and model in _ancestors(graph, name))


def test_cmp_block_is_read_by_no_other_model():
    graph = _graph()
    assert "cmp_block" in graph
    assert "stg_holdings" in _ancestors(graph, "cmp_block")
    assert "cmp_row_set" in graph["cmp_block"]
    assert _readers_outside_cmp(graph, "cmp_block") == []


def test_the_cmp_block_check_bites():
    # false-positive guards: a mart or an int_ model that gained a path to cmp_block is caught; a cmp_ model that reads it is not
    toy = {"cmp_block": {"cmp_row_set"}, "x": {"cmp_block"}, "fact_fund_period": {"x"}, "cmp_other": {"cmp_block"},
           "int_block_check": {"int_block"}}
    assert _readers_outside_cmp(toy, "cmp_block") == ["fact_fund_period", "x"]


# Text slice I task I5b: production's company sector cache (data/output/company_gics_cache.csv, source pipeline.company_gics_cache) is
# read by stg_company_gics alone, and only the company path (int_industry_company_gics, int_industry_gics_differ) reads that. The industry
# read and the text path (int_industry_read, int_industry_gics) and every covered text model stay free of it. And nothing in the warehouse
# writes to production: no SQL write statement in any model, macro or data test, no external materialization, no database file under data/,
# and the only Python under warehouse/ that names the cache file is the CI fixture runner, which copies the fixture's own small cache into
# its work folder (refused inside data/).
COMPANY_CACHE_SOURCE = re.compile(r"""source\(\s*['"]pipeline['"]\s*,\s*['"]company_gics_cache['"]\s*\)""")
COMPANY_SIDE = {"stg_company_gics", "int_industry_company_gics"}
FREE_OF_COMPANY_PATH = {"int_industry_read", "int_industry_read_ungraded", "int_industry_gics", "int_industry_gics_rule"}
# DuckDB statements that write a file or another database, and dbt configs that write outside the warehouse's own database file.
WRITE_STATEMENT = re.compile(r"\bcopy\b[^;]*\bto\b|\bexport\s+database\b|\battach\b|\bdetach\b|materialized\s*[=:]\s*['\"]?external"
                             r"|\blocation\s*=", re.I)
SQL_COMMENT = re.compile(r"--[^\n]*|\{#.*?#\}|/\*.*?\*/", re.S)


def _company_cache_readers():
    macros = _macros()
    return sorted(p.stem for p in (WAREHOUSE / "models").rglob("*.sql")
                  if any(COMPANY_CACHE_SOURCE.search(t) for t in _macro_texts(p.read_text(encoding="utf-8"), macros)))


def _write_hits(text):
    return [m.group(0) for m in WRITE_STATEMENT.finditer(SQL_COMMENT.sub("", text))]


def test_the_company_cache_is_read_by_its_staging_view_alone():
    assert _company_cache_readers() == ["stg_company_gics"]
    assert "company_gics_cache" in (WAREHOUSE / "models" / "staging" / "_sources.yml").read_text(encoding="utf-8")


def test_the_text_path_does_not_read_the_company_path():
    graph = _graph()
    assert FREE_OF_COMPANY_PATH <= set(graph) and COMPANY_SIDE <= set(graph)
    assert "stg_company_gics" in _ancestors(graph, "int_industry_company_gics")
    assert {"int_industry_gics", "int_industry_company_gics"} <= graph["int_industry_gics_differ"]
    bad = {}
    for name in sorted(graph):
        if name in FREE_OF_COMPANY_PATH or _covered(name):
            hits = sorted(_ancestors(graph, name) & COMPANY_SIDE)
            if hits:
                bad[name] = hits
    assert bad == {}, "text path models reading the company cache: %r" % bad
    assert not any(n.startswith("int_text_") for n in COMPANY_SIDE | {"int_industry_gics_differ"})


def test_the_company_path_check_bites():
    # false-positive guards: a read that gained the company model above it is caught; the company model reading the read is not a hit
    toy = {"int_industry_gics": {"x"}, "x": {"int_industry_company_gics"}, "int_industry_company_gics": {"stg_company_gics",
           "int_industry_read"}}
    assert _ancestors(toy, "int_industry_gics") & COMPANY_SIDE == {"int_industry_company_gics", "stg_company_gics"}
    assert _ancestors(toy, "int_industry_read") & COMPANY_SIDE == set()
    assert COMPANY_CACHE_SOURCE.search("from {{ source('pipeline', 'company_gics_cache') }}")
    assert not COMPANY_CACHE_SOURCE.search("from {{ source('pipeline', 'private_markets_holdings') }}")


def test_no_sql_writes_outside_the_warehouse_database():
    bad = {}
    for folder in ("models", "macros", "tests", "analyses", "snapshots"):
        for path in (WAREHOUSE / folder).rglob("*.sql") if (WAREHOUSE / folder).exists() else ():
            hits = _write_hits(path.read_text(encoding="utf-8"))
            if hits:
                bad[str(path.relative_to(WAREHOUSE))] = hits
    for name in ("dbt_project.yml", "profiles.yml"):
        hits = _write_hits((WAREHOUSE / name).read_text(encoding="utf-8").replace("#", "--"))
        if hits:
            bad[name] = hits
    assert bad == {}, "write statements or external materializations: %r" % bad
    profiles = (WAREHOUSE / "profiles.yml").read_text(encoding="utf-8")
    assert "data/" not in profiles.replace("\\", "/")


def test_the_write_detector_bites():
    assert _write_hits("copy (select 1) to '../data/output/company_gics_cache.csv' (header)")
    assert _write_hits("{{ config(materialized='external', location='../data/output/x.parquet') }}")
    assert _write_hits("attach '../data/output/x.duckdb' as p")
    # false positives: words in comments, a column named copy_count, a select of a 'to' column
    assert _write_hits("-- copy of the wrapper to the readings\nselect 1") == []
    assert _write_hits("select copy_count, valid_to from x") == []
    assert _write_hits("{# a wrapper copy, written to wrappers/ #} select 1") == []


def test_only_the_fixture_runner_names_the_company_cache_in_python():
    skip = {".venv", "target", "pytests", "__pycache__", "data"}
    found = sorted(str(p.relative_to(WAREHOUSE)).replace("\\", "/") for p in WAREHOUSE.rglob("*.py")
                   if not (set(p.relative_to(WAREHOUSE).parts) & skip)
                   and "company_gics_cache" in p.read_text(encoding="utf-8", errors="replace"))
    assert found == ["ci/run_fixture_build.py"]
    runner = (WAREHOUSE / "ci" / "run_fixture_build.py").read_text(encoding="utf-8")
    assert 'REPO / "data"' in runner and "output / \"company_gics_cache.csv\"" in runner


# Final fix wave of text slice I (F2, 2026-12-08): a structural guard on the printed-industry path. The rename to int_industry_* took these
# models out of test_no_text_model_reads_production (their names do not start int_text_); the owner's decision of 2026-12-07 (nothing in
# the industry read is filled from production) needs a guard on the graph, not only on the data.
#
# Former routes to production's holdings (stg_holdings), found by the whole-branch review. Slice 7 Task 3 (2026-12-17) removed the
# correction bridge: none of these reaches stg_holdings any more, and the guard asserts that. They stay named because they are still the
# models the industry read builds on:
#   int_row_corrected    the population: which positions are published after corrections, their fund and date
#                        (int_industry_heading_match, int_industry_corrected_page)
#   int_field_corrected  the corrected fair values the industry block tie sums (int_industry_block through int_block_check). The
#                        brief names the corrected fair values as an accepted route; the model that carries them is this one, not
#                        int_row_corrected (found when the guard was first run: six of the ten models reach stg_holdings only by it)
#   int_name_corrected   the corrected issuer names, the key of industry_filled's issuer fill (int_industry_read_ungraded)
# Until slice 7 Task 3 all three reached stg_holdings only because the correction stores were keyed on production rows
# (int_correction_target). No production industry, sector or GICS value travelled on them.
#
# No cycle or hidden path through the industry corrections: int_name_corrected reads int_correction_application, which reads
# int_correction_industry; but int_correction_industry compares a correction with the PRINTED industry (macro industry_printed_read, which
# reads no name correction and no fill), and int_name_corrected takes only outcomes of step 'text' from the application, so a held (or any)
# industry correction cannot change the issuer key industry_filled is matched on. Asserted below
# (test_industry_corrections_cannot_change_the_fill_issuer_key).
# Slice 6 S5 (2026-12-15, owner ruling 2026-12-14, fill traceability): the donor list of the issuer fill reads int_industry_read only.
PRINTED_INDUSTRY_PATH = ("int_industry_read_ungraded", "int_industry_read", "int_industry_block", "int_industry_gics",
                         "int_industry_gics_rule", "int_industry_freshness", "int_industry_heading_match",
                         "int_industry_corrected_page", "int_industry_held", "int_industry_finding", "int_industry_fill_donor")
FORMER_PRODUCTION_ROUTES = ("int_row_corrected", "int_field_corrected", "int_name_corrected")
COMPANY_LISTING = ("stg_company_gics", "int_industry_company_gics", "int_industry_gics_differ")


def _printed_industry_problems(graph, models=PRINTED_INDUSTRY_PATH):
    """(model, ancestor) pairs: stg_holdings reachable (slice 7 Task 3: nothing is cut out of the graph any more); any cmp_ model, the
    company sector cache or the company path among all ancestors."""
    problems = []
    for model in models:
        if "stg_holdings" in _ancestors(graph, model):
            problems.append((model, "stg_holdings"))
        for a in sorted(_ancestors(graph, model)):
            if a.startswith("cmp_") or a in COMPANY_LISTING:
                problems.append((model, a))
    return problems


def _is_finding_model(name):
    return "_held" in name or "_finding" in name or name.startswith("ledger_")


def _company_path_in_findings(graph):
    """(model, ancestor) pairs: a held, finding or ledger model with the company path above it (the company path is a listing)."""
    return [(name, a) for name in sorted(graph) if _is_finding_model(name)
            for a in sorted(_ancestors(graph, name) & {"int_industry_company_gics", "int_industry_gics_differ"})]


def test_printed_industry_path_reads_production_only_through_the_corrections():
    graph = _graph()
    assert set(PRINTED_INDUSTRY_PATH) <= set(graph)
    assert _printed_industry_problems(graph) == []
    # the former routes are still on the read's path, and stg_holdings is no longer above them
    assert "stg_holdings" not in _ancestors(graph, "int_industry_read")
    assert set(FORMER_PRODUCTION_ROUTES) <= _ancestors(graph, "int_industry_read")


def test_no_finding_model_reads_the_company_path():
    graph = _graph()
    assert {"int_industry_held", "int_industry_finding", "ledger_finding"} <= set(graph)
    assert _company_path_in_findings(graph) == []


def test_industry_corrections_cannot_change_the_fill_issuer_key():
    graph = _graph()
    # the correction is decided against the printed read, which has no name correction and no fill above it
    assert "industry_printed_read(" in _code_lines("int_correction_industry")
    for model in ("int_name_corrected", "int_industry_read_ungraded", "int_industry_read", "int_industry_corrected"):
        assert model not in _ancestors(graph, "int_correction_industry"), model
    assert "int_correction_industry" not in _ancestors(graph, "int_correction_industry")
    # the name correction takes text outcomes only from the application
    assert "a.outcome = 'applied' and a.step = 'text'" in _code_lines("int_name_corrected")


def test_the_printed_industry_check_bites():
    # planted toy graph, same selection and walking code. Caught: stg_holdings through a model in between, a cmp_ model, the company
    # path, the company cache. Slice 7 Task 3: the former accepted routes through int_row_corrected, int_field_corrected and
    # int_name_corrected are caught when they reach stg_holdings.
    toy = {
        "int_industry_read_ungraded": {"int_name_corrected"}, "int_name_corrected": {"int_row_corrected"},
        "int_row_corrected": {"int_correction_target"}, "int_correction_target": {"stg_holdings"},
        "int_industry_read": {"int_industry_read_ungraded", "int_industry_block"}, "int_industry_block": {"int_block_check"},
        "int_block_check": {"int_row_corrected", "int_field_corrected"}, "int_field_corrected": {"int_correction_target"},
        "int_industry_heading_match": {"x"}, "x": {"stg_holdings"},
        "int_industry_gics": {"cmp_industry"},
        "int_industry_freshness": {"int_industry_company_gics"}, "int_industry_company_gics": {"stg_company_gics"},
        "int_industry_held": {"stg_company_gics"},
    }
    models = ("int_industry_read", "int_industry_read_ungraded", "int_industry_block", "int_industry_heading_match",
              "int_industry_gics", "int_industry_freshness", "int_industry_held")
    found = _printed_industry_problems(toy, models)
    assert ("int_industry_heading_match", "stg_holdings") in found
    assert ("int_industry_gics", "cmp_industry") in found
    assert ("int_industry_freshness", "int_industry_company_gics") in found
    assert ("int_industry_freshness", "stg_company_gics") in found
    assert ("int_industry_held", "stg_company_gics") in found
    assert ("int_industry_read", "stg_holdings") in found and ("int_industry_read_ungraded", "stg_holdings") in found
    assert ("int_industry_block", "stg_holdings") in found
    # a cmp_ model behind a former route is caught
    toy2 = {"int_industry_read": {"int_row_corrected"}, "int_row_corrected": {"cmp_row_set"}}
    assert _printed_industry_problems(toy2, ("int_industry_read",)) == [("int_industry_read", "cmp_row_set")]


def test_the_finding_company_path_check_bites():
    # caught: a finding model reading the company model through a model in between, a ledger model reading the differ listing.
    # FALSE POSITIVES: a non-finding model (the mart) reading the company model, a finding model reading the text sector path.
    toy = {"int_industry_finding": {"y"}, "y": {"int_industry_company_gics"}, "ledger_state": {"int_industry_gics_differ"},
           "fact_observation": {"int_industry_company_gics"}, "int_text_name_held": {"int_industry_gics"}}
    assert _company_path_in_findings(toy) == [("int_industry_finding", "int_industry_company_gics"),
                                              ("ledger_state", "int_industry_gics_differ")]


# Slice 6 S2 and S3 (2026-12-14): the observation tables and the warehouse's own mart read the warehouse's values only. Owner rule: nothing
# in them may read production's values, ids or files. Slice 7 Task 3 (2026-12-17) paid the one exception, the correction key bridge:
# int_correction_target no longer reads stg_holdings, and the graph is no longer cut anywhere. None of the three reaches stg_holdings or
# another staging view of production's files, the company sector cache, a comparison model or a mart built from production.
# Footnote statuses slice (2026-12-17): int_position_commitment_status is a source of the long table (spec section 2); it reads the final cost
# and fair value, and only int_observation_field reads it.
OBSERVATION_MODELS = ("int_observation_field", "int_observation", "wh_fact_observation")
OBSERVATION_SOURCES = {"int_row_corrected", "int_field_classed", "int_field_corrected", "int_maturity_precision", "int_name_corrected",
                       "int_class_corrected", "int_industry_corrected", "int_industry_gics", "int_position_nonaccrual",
                       "int_position_status", "int_position_commitment_status", "observation_status"}
PRODUCTION_FILE_VIEWS = {"stg_holdings", "stg_fund_financials", "stg_position_pik_status", "stg_entity_lookup", "stg_cost_donor_audit",
                         "stg_filings_index", "stg_bdc_universe", "stg_cohort", "stg_company_gics"}


def _observation_problems(graph, models=OBSERVATION_MODELS):
    problems = []
    for model in models:
        for a in sorted(_ancestors(graph, model) & PRODUCTION_FILE_VIEWS):
            problems.append((model, a))
        for a in sorted(_ancestors(graph, model)):
            if a.startswith(("cmp_", "fact_", "dim_")) or a in {"stg_company_gics", "int_industry_company_gics"}:
                problems.append((model, a))
    return problems


def test_observation_models_read_no_production():
    graph = _graph()
    assert set(OBSERVATION_MODELS) <= set(graph)
    assert _observation_problems(graph) == []
    assert _observation_problems(graph, ("int_position_commitment_status",)) == []
    assert {m for m, refs in graph.items() if "int_position_commitment_status" in refs} == {"int_observation_field"}
    # the long table reads exactly the source models of the spec, the wide table only the long one, the mart only the wide one
    assert graph["int_observation_field"] == OBSERVATION_SOURCES
    assert graph["int_observation"] == {"int_observation_field"}
    assert graph["wh_fact_observation"] == {"int_observation"}
    # no accepted route is left (slice 7 Task 3): no production file view is an ancestor, with nothing cut out
    assert not (_ancestors(graph, "int_observation_field") & PRODUCTION_FILE_VIEWS)
    # no model of the warehouse's read side reads the observation tables
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert not (set(OBSERVATION_MODELS) & _ancestors(graph, path.stem)), path.stem


def test_observation_fields_are_not_narrowed_in_the_project():
    # var observation_fields_only narrows the field list for unit tests; set in dbt_project.yml it would drop fields from the build
    assert "observation_fields_only" not in (WAREHOUSE / "dbt_project.yml").read_text(encoding="utf-8")


def test_the_observation_check_bites():
    # caught: stg_holdings through a model in between, a production file view behind the accepted route, a mart, a cmp_ model, the
    # company path. Slice 7 Task 3: the old false positive, stg_holdings reached only through int_correction_target, is caught too.
    toy = {"int_observation_field": {"int_field_corrected", "x"}, "int_field_corrected": {"int_correction_target"},
           "int_correction_target": {"stg_holdings", "stg_fund_financials"}, "x": {"stg_holdings"},
           "int_observation": {"int_observation_field", "fact_observation"},
           "wh_fact_observation": {"int_observation", "cmp_rate"}}
    found = _observation_problems(toy)
    assert ("int_observation_field", "stg_holdings") in found
    assert ("int_observation", "fact_observation") in found
    assert ("wh_fact_observation", "cmp_rate") in found
    toy2 = {"int_observation_field": {"int_field_corrected"}, "int_field_corrected": {"int_correction_target"},
            "int_correction_target": {"stg_holdings"}}
    assert _observation_problems(toy2, ("int_observation_field",)) == [("int_observation_field", "stg_holdings")]
    toy3 = {"int_observation_field": {"int_industry_company_gics"}, "int_industry_company_gics": {"stg_company_gics"}}
    assert ("int_observation_field", "stg_company_gics") in _observation_problems(toy3, ("int_observation_field",))

# Slice 6 S4, S5 and S10a (2026-12-14): the facts, the reasons, the absent-rate groups, the three new finding models and their details,
# and the ledger's size model. A ledger rule reads the filing and the warehouse's own values only, never production's values, ids or
# files (owner ruling after S0). The same rule as the observation tables: with nothing cut out of the graph, none of them
# reaches a staging view of production's files; through any route, none reaches a comparison model, a mart or the company path.
REASON_AND_FINDING_MODELS = ("int_reason_fact", "int_unresolved_reason", "int_absent_rate_group", "int_unresolved_value_detail",
                             "int_unresolved_value_finding", "int_owner_rule_pending_detail", "int_owner_rule_pending_finding",
                             "int_absent_rate_detail", "int_absent_rate_finding", "ledger_finding_size")


def test_reason_and_finding_models_read_no_production():
    graph = _graph()
    assert set(REASON_AND_FINDING_MODELS) <= set(graph)
    assert _observation_problems(graph, REASON_AND_FINDING_MODELS) == []
    # the detector sees them: each reaches the observation table (or reads the finding models through the ledger macro)
    for model in REASON_AND_FINDING_MODELS[:-1]:
        assert "int_observation_field" in _ancestors(graph, model) or "int_observation" in _ancestors(graph, model), model
    # no model of the read side reads them
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert not (set(REASON_AND_FINDING_MODELS) & _ancestors(graph, path.stem)), path.stem


def test_the_reason_model_check_bites():
    # caught: a reason model reading a production file view through a model in between, a fact model reading a mart.
    # Slice 7 Task 3: the accepted correction bridge is caught too.
    toy = {"int_reason_fact": {"x"}, "x": {"stg_fund_financials"}, "int_unresolved_reason": {"fact_observation"}}
    found = _observation_problems(toy, ("int_reason_fact", "int_unresolved_reason"))
    assert ("int_reason_fact", "stg_fund_financials") in found and ("int_unresolved_reason", "fact_observation") in found
    toy2 = {"int_reason_fact": {"int_field_corrected"}, "int_field_corrected": {"int_correction_target"},
            "int_correction_target": {"stg_holdings"}}
    assert _observation_problems(toy2, ("int_reason_fact",)) == [("int_reason_fact", "stg_holdings")]


# Slice 6 S6a and S6 (2026-12-14): the page-over-tag reading rule, and the design checks' detail and draft finding models. A ledger rule
# (and a check that will become one) reads the filing and the warehouse's own values only, never production's values, ids or files
# (owner ruling after S0). Same rule as the observation tables: with nothing cut out of the graph, none reaches a staging
# view of production's files; through any route, none reaches a comparison model, a mart or the company path.
S6_CHECKS = ("rate_bound", "page_tag_differs", "concept_set_changed", "rate_legs", "negative_value", "value_ratio", "foreign_unit",
             "equity_shares", "past_maturity_accruing")
# Slice 6 S5 and S10 (2026-12-15): three finding models over existing data, built with the same macro: rows with no decided role,
# corrections not applied, the slice F statuses only a tag supports. unresolved_row reads the role reader and the filed context
# features, not the final values; correction_not_applied reads int_correction_application (the corrections' own outcomes; production is
# not reached at all since slice 7 Task 3).
S5_S10_CHECKS = ("unresolved_row", "correction_not_applied", "status_tag_only", "commitment_table")
# Slice 6 S5 (2026-12-15, owner ruling 2026-12-14): the industry fills taken from another filing under a non-industry heading. Reads
# int_industry_corrected and int_observation; production is not reached.
S5_INDUSTRY_CHECKS = ("industry_fill_other_filing",)
# Slice 6 S7 (2026-12-15): two former warning tests made finding sources with the same macro: published labels no rule could read
# (int_label_unparsed_detail reads the label read, the page name cells and int_observation) and positions whose printed reference-rate
# code no rule maps with no reference rate in the final read (int_reference_rate_unread_detail reads the two reference-rate reads
# and int_observation).
S7_CHECKS = ("label_unparsed", "reference_rate_unread")
S6_CHECK_MODELS = tuple(m for c in S6_CHECKS for m in ("int_%s_detail" % c, "int_%s_finding" % c))
S5_S10_CHECK_MODELS = tuple(m for c in S5_S10_CHECKS + S5_INDUSTRY_CHECKS + S7_CHECKS for m in ("int_%s_detail" % c, "int_%s_finding" % c))


def test_s6_check_models_read_no_production():
    graph = _graph()
    assert set(S6_CHECK_MODELS) <= set(graph)
    assert _observation_problems(graph, S6_CHECK_MODELS) == []
    # the detector sees them: each reaches the final values
    for model in S6_CHECK_MODELS:
        assert "int_observation_field" in _ancestors(graph, model) or "int_observation" in _ancestors(graph, model), model
    # each finding reads its own detail model; nothing reads a detail model but its finding, and no model names a finding in a ref
    # (the ledger models read them through macro ledger_finding_sources, ref(s.check), which this file graph does not resolve)
    for check in S6_CHECKS + S5_S10_CHECKS + S5_INDUSTRY_CHECKS + S7_CHECKS:
        assert "int_%s_detail" % check in graph["int_%s_finding" % check], check
    details = {"int_%s_detail" % c for c in S6_CHECKS + S5_S10_CHECKS + S5_INDUSTRY_CHECKS + S7_CHECKS}
    findings = {"int_%s_finding" % c for c in S6_CHECKS + S5_S10_CHECKS + S5_INDUSTRY_CHECKS + S7_CHECKS}
    assert {m for m, refs in graph.items() if refs & details} == findings
    assert {m for m, refs in graph.items() if refs & findings} == set()


def test_s5_s10_finding_models_read_no_production():
    graph = _graph()
    assert set(S5_S10_CHECK_MODELS) <= set(graph)
    assert _observation_problems(graph, S5_S10_CHECK_MODELS) == []
    # the detector sees them: the correction finding reads the application, and no production file is above it
    assert "int_correction_application" in graph["int_correction_not_applied_detail"]
    assert "stg_holdings" not in _ancestors(graph, "int_correction_not_applied_detail")
    assert "int_source_row" in graph["int_unresolved_row_detail"]
    assert "int_position_status_tag_only" in graph["int_status_tag_only_detail"]
    assert graph["int_industry_fill_other_filing_detail"] == {"int_industry_corrected", "int_observation"}
    # no model of the read side reads them
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert not (set(S5_S10_CHECK_MODELS) & _ancestors(graph, path.stem)), path.stem


def test_s6_checks_listed_once_and_in_the_ledger():
    # macro check_draft_sources lists exactly the checks with model files, each once; no draft model is left; every finding of the
    # list is a ledger source (owner checkpoint 2, 2026-12-15) and is sized
    macro = (WAREHOUSE / "macros" / "check_draft.sql").read_text(encoding="utf-8")
    listed = re.findall(r"'check': '(\w+)'", macro)
    assert sorted(listed) == sorted(S6_CHECKS + S5_S10_CHECKS + S5_INDUSTRY_CHECKS + S7_CHECKS) and len(listed) == len(set(listed))
    assert not list((WAREHOUSE / "models").rglob("*_finding_draft.sql"))
    ledger = (WAREHOUSE / "macros" / "ledger.sql").read_text(encoding="utf-8")
    for check in S6_CHECKS + S5_S10_CHECKS + S5_INDUSTRY_CHECKS + S7_CHECKS:
        line = [x for x in ledger.splitlines() if "'check': 'int_%s_finding'" % check in x]
        assert len(line) == 1 and "'size': true" in line[0], check


def test_s6a_page_over_tag_reads_no_production():
    graph = _graph()
    assert _observation_problems(graph, ("int_rate_page_over_tag",)) == []
    # it reads the accepted printed-rate read, never a proposed one
    ancestors = _ancestors(graph, "int_rate_page_over_tag")
    assert "int_text_rate_read" in ancestors
    assert not ({"int_text_rate_proposed", "int_text_check_number_tag"} & set(graph["int_rate_page_over_tag"]))
    # only int_field_classed (and the S6 checks through the observation table) build on it; no read-side model does
    assert {m for m, refs in graph.items() if "int_rate_page_over_tag" in refs} == {"int_field_classed"}
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert "int_rate_page_over_tag" not in _ancestors(graph, path.stem), path.stem


def test_margin_reading_absent_reads_no_production():
    # Slice 6 (2026-12-15): the R2b no-all-in reading rule. Same rule as the page-over-tag rule: no production file view (the accepted
    # correction bridge cut out), no comparison model or mart; it reads the accepted printed-rate read, never a proposed one; only
    # int_field_classed builds on it; no read-side model reaches it.
    graph = _graph()
    assert _observation_problems(graph, ("int_rate_margin_reading_absent",)) == []
    assert "int_text_rate_read" in graph["int_rate_margin_reading_absent"]
    assert not ({"int_text_rate_proposed", "int_text_check_number_tag"} & _ancestors(graph, "int_rate_margin_reading_absent"))
    assert {m for m, refs in graph.items() if "int_rate_margin_reading_absent" in refs} == {"int_field_classed"}
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert "int_rate_margin_reading_absent" not in _ancestors(graph, path.stem), path.stem


def test_the_s6_check_bites():
    # caught: a check reading a production file view through a model in between, a draft finding reading a comparison model.
    # Slice 7 Task 3: the accepted correction bridge is caught too.
    toy = {"int_rate_bound_detail": {"x"}, "x": {"stg_fund_financials"}, "int_rate_bound_finding": {"cmp_rate"}}
    found = _observation_problems(toy, ("int_rate_bound_detail", "int_rate_bound_finding"))
    assert ("int_rate_bound_detail", "stg_fund_financials") in found and ("int_rate_bound_finding", "cmp_rate") in found
    # a finding reading the status check (it reads production's fund financials file, stg_fund_financials) is caught: the reason
    # H5 and H6 of the slice F review are not findings (docs/s5_s6_ledger_entry_built.md)
    toy3 = {"int_status_tag_only_detail": {"int_position_status_check"}, "int_position_status_check": {"stg_fund_financials"}}
    assert ("int_status_tag_only_detail", "stg_fund_financials") in _observation_problems(toy3, ("int_status_tag_only_detail",))
    toy2 = {"int_negative_value_detail": {"int_observation"}, "int_observation": {"int_field_corrected"},
            "int_field_corrected": {"int_correction_target"}, "int_correction_target": {"stg_holdings"}}
    assert _observation_problems(toy2, ("int_negative_value_detail",)) == [("int_negative_value_detail", "stg_holdings")]

def test_older_finding_size_model_reads_no_production():
    # Slice 6 S8 (2026-12-15): int_finding_size_older sizes the ten older finding sources. It reads those finding models and their row
    # lists and the final values; the same rule as every ledger model: with nothing cut out, no production
    # file view; through any route, no comparison model, mart or company path. Nothing but the ledger (through macro
    # ledger_finding_sources, key size_model) reads it.
    graph = _graph()
    assert _observation_problems(graph, ("int_finding_size_older",)) == []
    assert "int_observation" in graph["int_finding_size_older"]
    assert {"int_text_rate_finding", "int_block_finding", "int_row_coverage_finding"} <= graph["int_finding_size_older"]
    assert {m for m, refs in graph.items() if "int_finding_size_older" in refs} == set()
    ledger = (WAREHOUSE / "macros" / "ledger.sql").read_text(encoding="utf-8")
    assert ledger.count("'size_model': 'int_finding_size_older'") == 10


# Slice 6 S9 and S10c (2026-12-15): the side-observation finding source and its staging, and the queue models of the status file.
# Same rule as every ledger model: no production file view (nothing cut out of the graph), and through any route no
# comparison model, mart or company path. The side-observation finding reads the store's staging only, and nothing but the ledger
# (through macro ledger_finding_sources) reads it.
S9_S10C_MODELS = ("stg_ledger_side_observation_hash", "stg_ledger_side_observation", "int_side_observation_finding",
                  "ledger_finding_attribute", "ledger_queue")


def test_s9_s10c_models_read_no_production():
    graph = _graph()
    assert set(S9_S10C_MODELS) <= set(graph)
    assert _observation_problems(graph, S9_S10C_MODELS) == []
    assert graph["int_side_observation_finding"] == {"stg_ledger_side_observation"}
    assert graph["stg_ledger_side_observation"] == {"stg_ledger_side_observation_hash"}
    assert graph["ledger_queue"] == {"ledger_state", "ledger_finding_attribute", "ledger_finding_size"}
    assert {m for m, refs in graph.items() if "int_side_observation_finding" in refs} == set()
    ledger = (WAREHOUSE / "macros" / "ledger.sql").read_text(encoding="utf-8")
    line = [x for x in ledger.splitlines() if "'check': 'int_side_observation_finding'" in x]
    assert len(line) == 1 and "'size': true" in line[0] and "'size_null_reason': 'not confirmed'" in line[0]


def test_the_s9_s10c_check_bites():
    # caught: the side-observation finding reading the warehouse's mart or a production file view through a model in between
    toy = {"int_side_observation_finding": {"stg_ledger_side_observation", "x"}, "x": {"stg_holdings"},
           "ledger_queue": {"fact_observation"}}
    found = _observation_problems(toy, ("int_side_observation_finding", "ledger_queue"))
    assert ("int_side_observation_finding", "stg_holdings") in found and ("ledger_queue", "fact_observation") in found


# Slice 7 task 4 (2026-12-17): int_correction_value_before holds the normalised value a new correction must state it replaces. A correction
# path reads no production: it has no ancestor among production's file views, a comparison model, a mart or the company path, and it is
# read by the screen alone. int_field_normalised has no correction model above it, so reading it makes no loop.
def test_correction_value_before_reads_no_production_and_makes_no_loop():
    graph = _graph()
    assert {"int_correction_value_before", "int_correction_value_before_read"} <= set(graph)
    assert _observation_problems(graph, ("int_correction_value_before", "int_correction_value_before_read")) == []
    # the read of the non-position contexts takes the macros of int_field_reread, never the model (which depends on the screen: a loop)
    assert "int_field_reread" not in _ancestors(graph, "int_correction_value_before")
    # Slice 7 Part 2 Task 4 (2026-12-18): int_position_value_before (kind agent) states the same value for every published position
    # and reads the same base, so it is the second reader. It is a dead end: no model reads it, it reads no production, and it is
    # no ancestor of the screen or of any correction model, so it makes no loop.
    assert {m for m, refs in graph.items() if "int_correction_value_before_read" in refs} == {"int_correction_value_before",
                                                                                              "int_position_value_before"}
    assert {m for m, refs in graph.items() if "int_position_value_before" in refs} == set()
    assert _observation_problems(graph, ("int_position_value_before",)) == []
    assert "int_field_reread" not in _ancestors(graph, "int_position_value_before")
    assert "stg_holdings" not in _ancestors(graph, "int_position_value_before")
    assert "stg_holdings" not in _ancestors(graph, "int_correction_value_before")
    assert {"int_correction_target", "int_field_normalised"} <= set(graph["int_correction_value_before"])
    assert {m for m, refs in graph.items() if "int_correction_value_before" in refs} == {"int_correction_screen"}
    assert not (_ancestors(graph, "int_field_normalised") & ({"int_correction_screen", "int_correction_application"} | CORRECTION_MODELS))
    # no model of the read side reaches it
    for path in sorted(p for p in (WAREHOUSE / "models").rglob("*.sql") if _covered(p.stem)):
        assert "int_correction_value_before" not in _ancestors(graph, path.stem), path.stem


def test_the_value_before_check_bites():
    # caught: the model reading a production file view through a model in between, and a loop through a correction model
    toy = {"int_correction_value_before": {"x"}, "x": {"stg_holdings"}}
    assert _observation_problems(toy, ("int_correction_value_before",)) == [("int_correction_value_before", "stg_holdings")]
    loop = {"int_field_normalised": {"int_correction_screen"}, "int_correction_screen": {"int_correction_value_before"},
            "int_correction_value_before": {"int_field_normalised"}}
    assert _ancestors(loop, "int_field_normalised") & {"int_correction_screen"} == {"int_correction_screen"}
