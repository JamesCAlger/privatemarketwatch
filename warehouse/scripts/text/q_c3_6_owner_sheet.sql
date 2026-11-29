-- C3 owner sheet (docs/c3_class_vocabulary.csv, written by scripts/text/l8_export_list.py). One line per class_text rule:
-- fund, source, printed text, key, positions (published after corrections, all quarters, whose text matches the rule's key while the
-- rule is in force; for a heading a position counts once), fair value in the fund's latest quarter (int_field_corrected fair_value,
-- after corrections), first and last quarter, our category / lien / type / condition, production's most common
-- asset_category / lien_position / instrument_type on those positions (fact_observation, published rows; ties by value) and how
-- many distinct non-empty values it holds there, our fields rolled up through int_class_rollup_resolved (issuer kind fund_vehicle
-- for fund_interest, company otherwise), and differs_from_production:
--   yes           a field our rule states rolls up to a value other than production's most common value (asset_category whenever
--                 the rule has a category; lien_position only where the rule states a lien; instrument_type only where it states a
--                 type; a field whose roll-up is undecided is not compared)
--   no            at least one field compared, none differs
--   not_compared  nothing to compare: no category (a lien-only or type-only rule, a states_no_class rule), no production row, or
--                 the combination has no roll-up
-- For a conditional rule the positions are all positions printing the text (no heading category is read before task C4).
-- Agreement with production is consistency, not correctness. Sorted by fund, then positions descending.
with pos as (
    select cik, accession, context_id, report_date from int_row_corrected where is_published
),
lq as (select cik, max(report_date) as lq from pos group by cik),
r as (select * from int_class_text_rule),
txt as (
    select p.cik, p.accession, p.context_id, p.report_date, 'instrument_text' as source, lower(n.value) as text_key
    from pos p join int_name_corrected n on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'instrument_text' and n.is_published and n.value is not null and trim(n.value) <> ''
    union
    select p.cik, p.accession, p.context_id, p.report_date, 'heading',
           regexp_replace(regexp_replace(regexp_replace(lower(coalesce(h.text, '')), '\(?\s*continued\s*\)?', '', 'g'),
                          '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g')
    from pos p join int_position_heading h on h.accession = p.accession and h.context_id = p.context_id
),
fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value'),
f as (
    select cik, accession_number as accession, src_context_id as context_id,
           nullif(trim(asset_category_as_read), '') as cat, nullif(trim(lien_position_as_read), '') as lien,
           nullif(trim(instrument_type_as_read), '') as typ
    from fact_observation where is_published
),
m as (
    select r.rule_id, t.accession, t.context_id, t.report_date, fv.fair_value, (t.report_date = lq.lq) as is_latest,
           f.accession is not null as has_prod, f.cat, f.lien, f.typ
    from r
    join txt t on t.cik = r.cik and t.source = r.source and t.text_key = r.text_key
        and (r.valid_from is null or t.report_date >= r.valid_from) and (r.valid_to is null or t.report_date <= r.valid_to)
    join lq on lq.cik = t.cik
    left join fv on fv.accession = t.accession and fv.context_id = t.context_id
    left join f on f.cik = t.cik and f.accession = t.accession and f.context_id = t.context_id
),
agg as (
    select rule_id, count(*) as positions, sum(fair_value) filter (where is_latest) as fair_value_latest,
           min(report_date) as first_quarter, max(report_date) as last_quarter, count(*) filter (where has_prod) as positions_with_prod
    from m group by rule_id
),
t1 as (select rule_id, arg_max(v, n order by v desc) as top, count(*) as dn from (select rule_id, coalesce(cat, '(empty)') as v, count(*) as n from m where has_prod group by all) group by rule_id),
t2 as (select rule_id, arg_max(v, n order by v desc) as top, count(*) as dn from (select rule_id, coalesce(lien, '(empty)') as v, count(*) as n from m where has_prod group by all) group by rule_id),
t3 as (select rule_id, arg_max(v, n order by v desc) as top, count(*) as dn from (select rule_id, coalesce(typ, '(empty)') as v, count(*) as n from m where has_prod group by all) group by rule_id),
ru as (
    select r.rule_id,
           case when x.prod_asset_category_status = 'value' then x.prod_asset_category end as roll_cat,
           x.prod_asset_category_status = 'value' as cat_ok,
           case when x.prod_lien_position_status = 'value' then x.prod_lien_position end as roll_lien,
           x.prod_lien_position_status = 'value' as lien_ok,
           case when x.prod_instrument_type_status = 'value' then x.prod_instrument_type end as roll_typ,
           x.prod_instrument_type_status = 'value' as typ_ok
    from r
    join int_class_rollup_resolved x
        on x.category = r.category and x.lien = coalesce(r.lien, '(empty)')
        and x.read_instrument_type = coalesce(r.instrument_type, '(empty)')
        and x.issuer_kind = case when r.category = 'fund_interest' then 'fund_vehicle' else 'company' end
        and x.rollup_status in ('complete', 'undecided')
),
cmp as (
    select r.rule_id, ru.roll_cat, ru.roll_lien, ru.roll_typ,
           coalesce(agg.positions_with_prod, 0) > 0 and ru.rule_id is not null and coalesce(ru.cat_ok, false) as c1,
           coalesce(agg.positions_with_prod, 0) > 0 and ru.rule_id is not null and r.lien is not null and coalesce(ru.lien_ok, false) as c2,
           coalesce(agg.positions_with_prod, 0) > 0 and ru.rule_id is not null and r.instrument_type is not null and coalesce(ru.typ_ok, false) as c3,
           t1.top as cat_top, t2.top as lien_top, t3.top as typ_top
    from r left join ru using (rule_id) left join agg using (rule_id)
    left join t1 using (rule_id) left join t2 using (rule_id) left join t3 using (rule_id)
)
select coalesce(d.fund_name, r.cik) as fund, r.cik, r.source, r.text_printed, r.text_key,
       coalesce(agg.positions, 0) as positions, agg.fair_value_latest, agg.first_quarter, agg.last_quarter,
       r.category, r.lien, r.instrument_type, array_to_string(r.under_category, '|') as under_category, r.states_no_class,
       t1.top as prod_asset_category_top, coalesce(t1.dn, 0) as prod_asset_category_n,
       t2.top as prod_lien_top, coalesce(t2.dn, 0) as prod_lien_n,
       t3.top as prod_type_top, coalesce(t3.dn, 0) as prod_type_n, coalesce(agg.positions_with_prod, 0) as positions_with_prod,
       cmp.roll_cat as rollup_asset_category, cmp.roll_lien as rollup_lien_position, cmp.roll_typ as rollup_instrument_type,
       case when not (cmp.c1 or cmp.c2 or cmp.c3) then 'not_compared'
            when (cmp.c1 and cmp.roll_cat is distinct from cmp.cat_top) or (cmp.c2 and cmp.roll_lien is distinct from cmp.lien_top)
                 or (cmp.c3 and cmp.roll_typ is distinct from cmp.typ_top) then 'yes'
            else 'no' end as differs_from_production,
       concat_ws('; ',
           case when cmp.c1 and cmp.roll_cat is distinct from cmp.cat_top then 'asset_category ' || coalesce(cmp.roll_cat, '(empty)') || ' vs ' || coalesce(cmp.cat_top, '(empty)') end,
           case when cmp.c2 and cmp.roll_lien is distinct from cmp.lien_top then 'lien ' || coalesce(cmp.roll_lien, '(empty)') || ' vs ' || coalesce(cmp.lien_top, '(empty)') end,
           case when cmp.c3 and cmp.roll_typ is distinct from cmp.typ_top then 'type ' || coalesce(cmp.roll_typ, '(empty)') || ' vs ' || coalesce(cmp.typ_top, '(empty)') end
       ) as difference,
       r.unsure_other is not null as unsure, r.unsure_other, r.note, r.rule_id
from r
left join dim_fund d on d.cik = r.cik
left join agg using (rule_id)
left join t1 using (rule_id) left join t2 using (rule_id) left join t3 using (rule_id)
left join cmp using (rule_id)
order by fund, positions desc, r.source, r.text_key
