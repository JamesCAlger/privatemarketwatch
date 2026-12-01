-- Totals slice T8: THIS TEST IS STRUCTURAL. Every finding model is in the ledger. Reads the project's graph (the
-- manifest) at run time: every model of this project whose name ends in _finding, other than ledger_finding itself, must
-- be an entry of macro ledger_finding_sources (macros/ledger.sql), and every entry must name such a model. Fails with one
-- row per model missing from the list and per listed model that does not exist. Ceiling 0, error. The pytest
-- test_ledger.py::test_every_finding_model_file_is_listed checks the same against the files under models/.
{%- set listed = [] -%}
{%- for s in ledger_finding_sources() -%}{%- do listed.append(s['check']) -%}{%- endfor -%}
{%- set found = [] -%}
{%- if execute -%}
{%- for node in graph.nodes.values() -%}
{%- if node.resource_type == 'model' and node.package_name == project_name and node.name.endswith('_finding') and node.name != 'ledger_finding' -%}
{%- do found.append(node.name) -%}
{%- endif -%}
{%- endfor -%}
{%- endif -%}
{%- set problems = [] -%}
{%- for name in found | sort -%}{%- if name not in listed -%}{%- do problems.append((name, 'finding model not listed in ledger_finding_sources')) -%}{%- endif -%}{%- endfor -%}
{%- if execute -%}
{%- for name in listed | sort -%}{%- if name not in found -%}{%- do problems.append((name, 'listed model is not a finding model of this project')) -%}{%- endif -%}{%- endfor -%}
{%- endif %}
select * from (values ('-', '-')) as t(model, problem) where false
{% for name, problem in problems %}
union all select '{{ name }}', '{{ problem }}'
{% endfor %}
