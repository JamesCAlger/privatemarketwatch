-- Task T1, open item for T2: the published positions that a correction adds (row_reason correction_adds_row) on a
-- context with no investment identifier member. Per row: fund, accession, report date, context, its role in
-- int_source_row (rule 1 before T1, rule 10 after), the issuer member on it, its fair value after corrections, the
-- correction ids, and the filed published positions of the same filing of the same issuer: identifier label, with
-- letters and digits only and lowercased, starts with the first 15 characters of the issuer member's local name
-- (prefix and 'Member' removed, same normalisation). A crude name key, read by eye below; it can miss an issuer whose
-- label words differ from the member. Columns: how many, their fair value sum, how many equal this fair value.
-- Read-only.
with added as (
    select r.accession, r.context_id, r.cik, r.report_date, r.row_correction_ids
    from int_row_corrected r
    where r.row_reason = 'correction_adds_row'
)
, fv as (
    select accession, context_id, value from int_field_corrected where field = 'fair_value'
)
, issuer as (
    select a.*, m.member
        , left(regexp_replace(lower(regexp_replace(regexp_replace(m.member, '^.*:', ''), 'Member$', '')), '[^a-z0-9]', '', 'g'), 15) as issuer_key
    from added a
    join stg_filed_context_member m on m.accession = a.accession and m.context_id = a.context_id
)
, filed as (
    select p.accession, p.context_id, cf.identifier_label, pf.value
        , regexp_replace(lower(cf.identifier_label), '[^a-z0-9]', '', 'g') as label_key
    from int_row_corrected p
    join fv pf on pf.accession = p.accession and pf.context_id = p.context_id
    join int_context_feature cf on cf.accession = p.accession and cf.context_id = p.context_id
    where p.is_published and p.row_reason = 'filed'
)
select i.cik, i.accession, i.report_date, i.context_id
    , s.role || '/' || s.role_rule as role_filed
    , i.member
    , f.value as fair_value
    , i.row_correction_ids
    , count(p.context_id) as same_issuer_positions
    , sum(p.value) as same_issuer_fair_value
    , count(p.context_id) filter (where p.value = f.value) as same_issuer_equal_fv
    , string_agg(p.identifier_label || ' = ' || cast(p.value as varchar), ' || ') as same_issuer_labels
from issuer i
join int_source_row s on s.accession = i.accession and s.context_id = i.context_id
left join fv f on f.accession = i.accession and f.context_id = i.context_id
left join filed p on p.accession = i.accession and starts_with(p.label_key, i.issuer_key)
group by all
order by i.report_date, i.context_id
