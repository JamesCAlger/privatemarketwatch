-- Text slice C task C5 (2026-11-29; fix round 1, rulings 23 to 25): the freshness listing. Where the printed page and the XBRL label
-- drift apart between a fund's consecutive quarters. A listing only: it changes no value and does not say which side is stale. Keyed on
-- TEXT, not on a position (the warehouse matches no position across quarters, and this model builds none): a text key can sit on
-- several positions in one quarter, so the SET of values under the key in the previous quarter is compared with the set in this quarter
-- and a row is written only when the two sets differ.
-- Kinds (field in brackets):
--   page_class_changed_label_same   same filed label text in q-1 and q; the class the PAGE gives (cell, heading or role, never the
--                                   label fallback) differs  [category, lien, instrument_type]. Ruling 24: evaluated for a field only
--                                   where the LABEL source states that field for a position under the key in BOTH quarters; where it
--                                   does not the key is not applicable for that field: no row (counted in q_c5_13_not_applicable.sql)
--   label_class_changed_page_same   same printed issuer and instrument text; the class the LABEL gives differs  [category, lien, instrument_type]
--   page_text_changed_label_same    same filed label text; the printed instrument text differs  [text]
--   label_text_changed_page_same    same printed issuer and instrument text; the label's instrument part differs  [text]
-- Ruling 23: kinds 2, 3 and 4 compare TEXT on the normalised form of macro text_alnum_key (lower case, only a-z and 0-9). Kind 2 and 4
-- match the printed pair on that form too; kinds 1 and 3 match the filed label as written. Classes (kinds 1, 2) are controlled codes and
-- are compared as they are. The raw texts stay in values_before / values_after (the first raw text of each normalised value) and key_text.
-- A pair that differs only before normalisation is not a row.
-- Ruling 25: difference_kind on text rows: prefix_only where every normalised value on one side ends with a value on the other (the text only
-- gained or lost words at the front: the tail of an issuer list leaks into the instrument text), else other. Null on class rows.
-- The label's instrument part is other_value on the page row of int_text_name_read (the name read keeps the label's text there, as
-- normalised by the read; a label_only row exists only where the page has no value, so it has no printed key).
-- Previous quarter = the fund's previous report date present in the read. A gap of more than one quarter is not comparable: no row.
-- A row needs a value on both sides (a side with no value is a coverage change, not a drift). positions_before / positions_after count
-- the positions under the key that gave a value on the compared side; key_is_unique: one such position in both quarters. The other rows
-- can be a position added or removed under the same text.
-- Columns: cik, report_date, previous_report_date, kind, field, key_text, values_before, values_after (raw, in order of the normalised
-- value, joined with ' | '), positions_before, positions_after, key_is_unique, difference_kind.
-- Agreement or drift here is a statement about texts the same filer typed, not about which is right. No page was read by a person.
-- Read side only: no path to corrections or production (pytests/test_text_models_no_production.py).
with pos as (
    select distinct accession, context_id, cik, report_date
    from {{ ref('int_text_class_read') }}
    where is_published
),

quarters as (
    select cik, report_date
        , lag(report_date) over (partition by cik order by report_date) as previous_report_date
    from (select distinct cik, report_date from pos)
),

comparable as (
    select cik, report_date, previous_report_date
    from quarters
    where previous_report_date is not null
        and date_diff('month', previous_report_date, report_date) <= 3
),

fields as (
    select unnest(['category', 'lien', 'instrument_type']) as field
),

lbl as (
    select p.cik, p.report_date, p.accession, p.context_id, nullif(trim(l.label_filed), '') as label_text
    from pos as p
    inner join {{ ref('int_label') }} as l using (accession, context_id)
),

nm as (
    select accession, context_id
        , max(nullif(trim(value), '')) filter (where part = 'issuer' and source = 'page') as page_issuer
        , max(nullif(trim(value), '')) filter (where part = 'instrument_text' and source = 'page') as page_instrument
        , max(nullif(trim(other_value), '')) filter (where part = 'instrument_text' and source = 'page') as label_instrument
    from {{ ref('int_text_name_read') }}
    where part in ('issuer', 'instrument_text')
    group by 1, 2
),

printed as (
    select p.cik, p.report_date, p.accession, p.context_id
        , nm.page_issuer || ' | ' || nm.page_instrument as printed_key
        , {{ text_alnum_key('nm.page_issuer') }} || '|' || {{ text_alnum_key('nm.page_instrument') }} as printed_match
        , nm.page_instrument, nm.label_instrument
    from pos as p
    inner join nm using (accession, context_id)
    where {{ text_alnum_key('nm.page_issuer') }} is not null and {{ text_alnum_key('nm.page_instrument') }} is not null
),

page_cls as (
    select accession, context_id, field, value
    from {{ ref('int_text_class_read') }}
    where is_published and source in ('cell', 'heading', 'role') and value is not null
        and field in ('category', 'lien', 'instrument_type')
),

label_cls as (
    select accession, context_id, field, value
    from {{ ref('int_text_class_source') }}
    where source = 'label' and value is not null and field in ('category', 'lien', 'instrument_type')
),

obs as (
    -- kind 1: the label's own class value rides along (label_value) to show that the label states the field
    select l.cik, l.report_date, 'page_class_changed_label_same' as kind, f.field
        , l.label_text as key_match, l.label_text as key_display
        , l.accession || '/' || l.context_id as position_id
        , c.value as value_raw, c.value as value_norm, lc.value as label_value
    from lbl as l
    cross join fields as f
    left join page_cls as c on c.accession = l.accession and c.context_id = l.context_id and c.field = f.field
    left join label_cls as lc on lc.accession = l.accession and lc.context_id = l.context_id and lc.field = f.field
    where l.label_text is not null
    union all
    -- kind 2
    select p.cik, p.report_date, 'label_class_changed_page_same', f.field, p.printed_match, p.printed_key
        , p.accession || '/' || p.context_id, c.value, c.value, null
    from printed as p
    cross join fields as f
    left join label_cls as c on c.accession = p.accession and c.context_id = p.context_id and c.field = f.field
    union all
    -- kind 3
    select l.cik, l.report_date, 'page_text_changed_label_same', 'text', l.label_text, l.label_text
        , l.accession || '/' || l.context_id, nm.page_instrument, {{ text_alnum_key('nm.page_instrument') }}, null
    from lbl as l
    inner join nm using (accession, context_id)
    where l.label_text is not null
    union all
    -- kind 4
    select cik, report_date, 'label_text_changed_page_same', 'text', printed_match, printed_key
        , accession || '/' || context_id, label_instrument, {{ text_alnum_key('label_instrument') }}, null
    from printed
),

vals as (
    select cik, report_date, kind, field, key_match, value_norm, min(value_raw) as value_raw
    from obs
    where value_norm is not null
    group by 1, 2, 3, 4, 5, 6
),

vagg as (
    select cik, report_date, kind, field, key_match
        , list(value_norm order by value_norm) as vn
        , list(value_raw order by value_norm) as vr
    from vals
    group by 1, 2, 3, 4, 5
),

pagg as (
    select cik, report_date, kind, field, key_match
        , min(key_display) as key_text
        , count(distinct position_id) filter (where value_norm is not null) as positions
        , count(distinct position_id) filter (where label_value is not null) as label_positions
    from obs
    group by 1, 2, 3, 4, 5
),

grouped as (
    select v.cik, v.report_date, v.kind, v.field, v.key_match, v.vn, v.vr, p.key_text, p.positions, p.label_positions
    from vagg as v
    inner join pagg as p using (cik, report_date, kind, field, key_match)
)

select cur.cik
    , cur.report_date
    , cmp.previous_report_date
    , cur.kind
    , cur.field
    , cur.key_text
    , array_to_string(prev.vr, ' | ') as values_before
    , array_to_string(cur.vr, ' | ') as values_after
    , prev.positions as positions_before
    , cur.positions as positions_after
    , prev.positions = 1 and cur.positions = 1 as key_is_unique
    , case
        when cur.field <> 'text' then null
        when list_bool_and(list_transform(cur.vn, a -> list_bool_or(list_transform(prev.vn, b -> ends_with(a, b) or ends_with(b, a)))))
            and list_bool_and(list_transform(prev.vn, b -> list_bool_or(list_transform(cur.vn, a -> ends_with(a, b) or ends_with(b, a)))))
            then 'prefix_only'
        else 'other'
      end as difference_kind
from grouped as cur
inner join comparable as cmp on cmp.cik = cur.cik and cmp.report_date = cur.report_date
inner join grouped as prev
    on prev.cik = cur.cik and prev.report_date = cmp.previous_report_date
    and prev.kind = cur.kind and prev.field = cur.field and prev.key_match = cur.key_match
where len(prev.vn) > 0 and len(cur.vn) > 0 and prev.vn <> cur.vn
    and (cur.kind <> 'page_class_changed_label_same' or (prev.label_positions > 0 and cur.label_positions > 0))
