-- Task T2, item 1 (controller ruling R8): the published positions a correction adds (row_reason correction_adds_row)
-- on a rule 10 aggregate context. Does each one's fair value equal the SUM of the issuer's other published positions of
-- the same filing, to the printing unit (the decimals of the context's fair-value fact: -5 is 100,000)?
-- The issuer's other positions: published rows of the same filing (int_row_corrected, is_published, not this row) that
-- either (a) carry the same member on the issuer axis as this context (an identifier context that also carries the
-- issuer member), or (b) whose identifier label, letters and digits only and lowercased, starts with the first 15
-- characters of the issuer member's local name (prefix and 'Member' removed; T1's crude key, q_t1_4_ares_add_row.sql).
-- Values: int_field_corrected fair_value (the published value) for both sides; also the filed fair value of this
-- context. Columns: positions matched by (a) and by (b), their sum, this value, difference, equal to the unit, labels.
-- Read-only.
with added as (
    select r.accession, r.context_id, r.cik, r.report_date, r.row_correction_ids
    from int_row_corrected r
    join int_source_row s on s.accession = r.accession and s.context_id = r.context_id
    where r.row_reason = 'correction_adds_row' and s.role_rule = 10
)
, fv as (
    select accession, context_id, value from int_field_corrected where field = 'fair_value'
)
, issuer as (
    select a.*, m.member, m.axis
        , left(regexp_replace(lower(regexp_replace(regexp_replace(m.member, '^.*:', ''), 'Member$', '')), '[^a-z0-9]', '', 'g'), 15) as issuer_key
    from added a
    join stg_filed_context_member m on m.accession = a.accession and m.context_id = a.context_id
)
, unit as (
    select a.accession, a.context_id, a.fair_value_decimals, power(10, -a.fair_value_decimals) as unit
    from int_aggregate a semi join added d on d.accession = a.accession and d.context_id = a.context_id
)
, published as (
    select p.accession, p.context_id, cf.identifier_label, pf.value
        , regexp_replace(lower(cf.identifier_label), '[^a-z0-9]', '', 'g') as label_key
    from int_row_corrected p
    join fv pf on pf.accession = p.accession and pf.context_id = p.context_id
    join int_context_feature cf on cf.accession = p.accession and cf.context_id = p.context_id
    where p.is_published
)
, same_member as (
    select distinct i.accession, i.context_id as added_context, p.context_id
    from issuer i
    join stg_filed_context_member m on m.accession = i.accession and m.member = i.member and m.context_id <> i.context_id
    join published p on p.accession = m.accession and p.context_id = m.context_id
)
, same_label as (
    select distinct i.accession, i.context_id as added_context, p.context_id
    from issuer i
    join published p on p.accession = i.accession and starts_with(p.label_key, i.issuer_key) and p.context_id <> i.context_id
)
, others as (
    select accession, added_context, context_id, bool_or(src = 'member') as by_member, bool_or(src = 'label') as by_label
    from (select *, 'member' as src from same_member union all select *, 'label' from same_label)
    group by 1, 2, 3
)
select i.report_date, i.accession, i.context_id, regexp_replace(i.member, '^.*:', '') as issuer_member
    , i.row_correction_ids
    , cf.fair_value as filed_fair_value
    , f.value as this_value
    , u.unit
    , count(o.context_id) filter (where o.by_member) as others_by_member
    , count(o.context_id) filter (where o.by_label) as others_by_label
    , count(o.context_id) as others
    , sum(p.value) as others_sum
    , f.value - sum(p.value) as difference
    , abs(f.value - coalesce(sum(p.value), 0)) < u.unit as equal_to_unit
    , string_agg(p.identifier_label || ' = ' || cast(p.value as varchar), ' || ' order by p.identifier_label) as other_positions
from issuer i
join int_context_feature cf on cf.accession = i.accession and cf.context_id = i.context_id
left join fv f on f.accession = i.accession and f.context_id = i.context_id
left join unit u on u.accession = i.accession and u.context_id = i.context_id
left join others o on o.accession = i.accession and o.added_context = i.context_id
left join published p on p.accession = o.accession and p.context_id = o.context_id
group by i.report_date, i.accession, i.context_id, i.member, i.row_correction_ids, cf.fair_value, f.value, u.unit
order by i.report_date, i.context_id
