-- Text slice L measurement 1, 2026-11-26: three sample labels per fund and quarter (published positions), to see the
-- label formats. Label = int_context_feature.identifier_label. Read-only.
with p as (
    select pp.cik, pp.report_date, cf.identifier_label as label
        , row_number() over (partition by pp.cik, pp.report_date order by hash(cf.identifier_label)) as rn
    from int_page_position pp
    join int_context_feature cf using (accession, context_id)
    where pp.is_published
)
select cik, report_date, string_agg(left(label, 110), '  ##  ') as samples
from p where rn <= 3 group by 1, 2 order by 1, 2
