-- Slice 6 S6a (2026-12-14): the page-over-tag reading rule keeps to its definition. Error, ceiling 0. Fails on:
--   two rows for one position;
--   a decided row whose interest_rate is not the page number, or whose cash leg is not the page less the PIK rate (the page where no
--   PIK rate is a value), or with no reading rule id;
--   a decided tags_differ row whose page number is not one of the position's interest-rate tags;
--   a row that is not decided and carries a value;
--   a decided row whose page number is read from a cell in the column the fund's page name rule takes the issuer or instrument from
--   (the reason page_in_name_column must have caught it first).
{% set tol = var('text_number_tolerance') %}
with r as (select * from {{ ref('int_rate_page_over_tag') }})

select accession, context_id, 'two rows for one position' as problem
from r group by accession, context_id having count(*) > 1
union all
select accession, context_id, 'decided value is not the page number or its cash leg'
from r
where decision = 'page'
  and (interest_rate is distinct from page_value
       or abs(interest_rate_cash - (page_value - coalesce(pik_rate, 0))) > 1e-9 or interest_rate_cash is null
       or reading_rule_id is null)
union all
select accession, context_id, 'tags_differ decided on a page number that is no tag'
from r
where decision = 'page' and case_kind = 'tags_differ'
  and not coalesce(list_bool_or(list_transform(tag_values, x -> abs(x - page_value) <= {{ tol }})), false)
union all
select accession, context_id, 'not decided and carries a value'
from r
where decision <> 'page' and (interest_rate is not null or interest_rate_cash is not null)
union all
select r.accession, r.context_id, 'decided on a page number read from the name column'
from r
join {{ ref('int_text_rate_read_cell') }} c on c.accession = r.accession and c.context_id = r.context_id
join {{ ref('int_text_column_unit') }} u on u.unit_key = c.unit_key
join {{ ref('int_page_name_rule') }} n on n.cik = u.cik and n.table_signature = u.table_signature
    and u.header_signature in (n.issuer_column, n.instrument_column)
where r.decision = 'page' and c.status = 'read' and c.field in ('all_in_rate', 'fixed_rate')
