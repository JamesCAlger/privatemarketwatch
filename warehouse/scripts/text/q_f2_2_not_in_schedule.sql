-- Text slice F task F2f (2026-12-10): footnotes the filer tags to a published position whose number is printed nowhere in the
-- schedule tables (int_footnote_scope.scope not_in_schedule, tagged_positions > 0). Read only. One row per footnote, with what
-- could explain it: the list it sits in and whether that list is a schedule's, the tables its tagged facts are printed in,
-- and whether the tagged positions are printed in a schedule table at all.
with s as (
    select s.*, f.text, f.list_seq, f.label_source, f.position_table_before
    from int_footnote_scope s join int_footnote_printed f using (accession, footnote_key)
    where s.scope = 'not_in_schedule' and s.tagged_positions > 0
)

, fact_table as (
    select ff.accession, ff.footnote_id, count(distinct fa.fact_id) as facts
        , count(distinct r.table_index) as tables_of_tagged_facts
        , count(distinct r.table_index) filter (where t.table_index is not null) as schedule_tables_of_tagged_facts
        , count(distinct fa.concept_local) as concepts, min(fa.concept_local) as a_concept
    from stg_filed_fact_footnote ff
    join stg_filed_fact fa on fa.accession = ff.accession and fa.fact_id = ff.fact_id
    left join stg_filed_fact_placement pl on pl.accession = fa.accession and pl.fact_id = fa.fact_id
    left join stg_filed_document_row r on r.accession = pl.accession and r.row_index = pl.row_index
    left join int_page_table t on t.accession = r.accession and t.table_index = r.table_index
    where (ff.accession, ff.footnote_id) in (select accession, footnote_key from s)
    group by 1, 2
)

select s.cik, s.report_date, s.label, s.tagged_positions, s.list_positions
    , exists (select 1 from int_footnote_table_list tl where tl.accession = s.accession and tl.list_seq = s.list_seq) as list_is_a_schedules
    , ft.facts, ft.tables_of_tagged_facts, ft.schedule_tables_of_tagged_facts, ft.a_concept
    , substr(s.text, 1, 110) as text
from s left join fact_table ft on ft.accession = s.accession and ft.footnote_id = s.footnote_key
order by s.cik, s.report_date, s.label
