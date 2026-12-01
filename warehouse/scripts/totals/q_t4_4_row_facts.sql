-- T4 defect 2: the facts placed on printed rows 950 to 958 of the 2025-03-31 filing of the fund named in the HANDOFF
-- (accession below): concept, context, role and rule, value, hidden flag; and the rows' cells. Read-only. Run from
-- warehouse/.
select fp.row_index, fp.cell_index, fp.in_hidden, f.concept_local, fp.context_id, x.role, x.role_rule, x.rule_id
    , f.value_numeric, cf.identifier_label
    , (select array_to_string(list_filter(d.cells, z -> trim(z) <> ''), ' | ') from stg_filed_document_row d
       where d.accession = fp.accession and d.row_index = fp.row_index)[1:160] as cells
from stg_filed_fact_placement fp
join stg_filed_fact f on f.accession = fp.accession and f.fact_id = fp.fact_id
left join int_source_row x on x.accession = fp.accession and x.context_id = fp.context_id
left join int_context_feature cf on cf.accession = fp.accession and cf.context_id = fp.context_id
where fp.accession = '0001812554-25-000030' and fp.row_index between 950 and 958
order by fp.row_index, fp.cell_index
