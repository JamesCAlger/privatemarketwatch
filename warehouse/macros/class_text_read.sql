{#
  Text slice C task C4 (2026-11-29, controller ruling 15; fix round 1, rulings 16 to 20): the class read. ONE definition, called from
  the read side (int_text_class_source, int_text_class_read: positions published before corrections, no path to corrections) and from
  the after-corrections entry point int_class_corrected_page (the positions a correction made published, and the positions whose
  instrument text a correction changed: the pattern of task L11 part B). The read keeps no path to corrections; nothing here reads
  production.

  Inputs (relations, CTE names or subqueries):
    pos      one row per position: accession, context_id, cik, report_date, is_published, is_cash
    cell     the page instrument text: accession, context_id, text (at most one row per position)
    heading  every heading above the position: accession, context_id, heading_rank (1 = the nearest: int_position_heading numbers
             the kept headings by their row, nearest first), distance_rows, text
    label    the label's instrument part: accession, context_id, text (at most one row per position)

  class_text_sources(pos, cell, heading, label): what each source states. One row per (position, source, field, rule) where the rule
    states a value for the field. Sources: cell (the instrument text through the fund's instrument_text rules), heading (each heading
    above the position through the fund's heading rules), label (the label's instrument part through the same instrument_text rules).
    Superseded section headings (ruling 18): the nearest heading that states a CATEGORY is the lead category heading; a farther
    heading whose category conflicts with it (not equal, neither the parent of the other) is a superseded section: it gives NO
    field. It has one row (field category, is_superseded true, is_lead false) so that it can be listed. A farther heading with a
    compatible category, or with no category (an issuer-kind industry heading, a lien-only heading), gives the fields it states.
    A conditional instrument_text rule (under_category) is evaluated against the lead category heading's category (macro
    class_text_rule_fires). is_lead: for heading rows, the nearest non-superseded heading that states THIS field (fields one by one);
    true for every cell and label row. heading_rank and heading_distance only on heading rows.
    rule_key (ruling 20): md5 of the rule's fund, source, text key, dates AND its mapped values (category, lien, instrument_type,
    issuer_kind, under_category), so a remapped text gets a new key and a new finding id. 'role' is the cash flag.
    The keys are the C3 macros (class_text_key_instrument, class_text_key_heading); the match is exact on the key, never a word rule.

  class_text_read(pos, cell, heading, label): one value per (position, field), wide, with what was held. See int_text_class_read for
    every column. The rules, in short:
    category  the heading leads (owner answer 1). Heading parent (seed class_category.parent) and cell child: the child, refined.
              Cell parent and heading child: the heading's child, refined. Equal: agree. Outside the family: the heading's value,
              the cell's held (cell_differs_from_heading), differ. One source: one_source. No page source: on a cash row
              (pos.is_cash) category cash, source role (ruling 14); else the label's category (label_only, ruling 16); else
              no_value. A cash row whose page text gives a category other than cash: the text's value is published and the role's
              cash is held (cash_text_differs).
    lien      the heading leads; agree / differ / one_source / label_only / no_value, no parent relation. Published only where the
              published category takes a lien (class_category.takes_lien). Where it takes none (or there is no category) the lien is
              not_compared, its value empty, and a lien the cell or the lead heading stated is held (lien_without_debt); a label lien
              is not held.
    instrument_type  the cell leads; the heading's type where the cell is silent (one_source); both and different: the cell's, the
              heading's held (cell_differs_from_heading), differ; no page source: the label's (label_only).
    issuer_kind  fund_vehicle where any page source states it (ruling 11), else the label's (label_only), else empty (no_value). The
              default company is applied only where the roll-up is looked up (int_class_position).
    fund-vehicle step (owner ruling of 2026-11-30, HANDOFF ruling 56: an ownership interest in a joint venture or fund vehicle is
              fund_interest in every fund)  where a PAGE text, that is the cell or a non-superseded heading and not the label, states the issuer kind
              fund_vehicle and the category decided above has a fund_vehicle_category in seed class_category (equity_unspecified,
              common_equity, preferred_equity), that value (fund_interest) is published. Status, source and rule stay those of the
              reading that gave the ownership category; fund_vehicle_step_from holds that category; the grade is untested (no page
              source states fund_interest itself). The label's category is compared through the same step. Ruling 57 (owner
              2026-11-30): debt_security (a bond, note or certificate of the vehicle) is stepped too; its printed lien is then held
              as lien_without_debt (fund_interest takes no lien) and its type stays. A loan, debt_unspecified, a warrant and a
              structured tranche keep their category (the loan boundary is the controller's). Joint venture against passive fund interest (the owner's "control
              differences") is not modelled; the printed heading text stays available. Held values are unchanged (a joint venture
              section over an equity cell is still held as cell_differs_from_heading).
    label fallback (ruling 16)  only where NO page source states the field, and only where the label does not contradict the page on
              category: the label's category is empty, or the page has no category, or the two are equal or parent and child. A
              label value the guard blocks is held (label_contradicts_page). Grade untested, status label_only, source label.
    grade     checked where the two page sources (cell and heading) state the same value for the field (status agree); untested
              otherwise (refined, one_source, differ, label_only, the role's cash); null where there is no value.
    heading_conflict  two non-superseded class headings above the position state different values for one field (with ruling 18
              this is left for lien and type under headings of one category family): the nearest leads, each farther value held.
    superseded_section_heading  a superseded section heading (above), listed on the category row against the lead category heading:
              page layout, not a disagreement (int_position_heading keeps an earlier section above the one that replaced it; the
              slice P limit recorded in tests/baseline_int_position_heading_sibling_sections.sql).
    label check  where the label states a value for a field the page publishes (source cell or heading): agree (equal), refines
              (one is the parent of the other), agrees_with_other_source (status differ and the label equals the page source that
              lost: the disagreement is already held once, ruling 19), differ (held: label_differs). The page value stands.
  Agreement between these sources is consistency between texts the same filer typed, not correctness. No page was read by a person.
#}
{% macro class_text_sources(pos, cell, heading, label) %}
(
    with p as (
        select accession, context_id, cik, report_date from {{ pos }}
    )

    , cat_seed as (
        select value, parent from {{ ref('class_category') }}
    )

    , rule as (
        select r.*, {{ class_text_rule_key('r') }} as rule_key
        from {{ ref('int_class_text_rule') }} r
    )

    , heading_keyed as (
        -- the key is computed before the join (an expression in the join condition is not hashed)
        select p.accession, p.context_id, p.cik, p.report_date, h.heading_rank, h.distance_rows
            , {{ class_text_key_heading('h.text') }} as text_key
        from p
        join {{ heading }} h on h.accession = p.accession and h.context_id = p.context_id
    )

    , heading_rule as (
        select h.accession, h.context_id, h.heading_rank, h.distance_rows, r.rule_id, r.rule_key
            , r.category, r.lien, r.instrument_type, r.issuer_kind
        from heading_keyed h
        join rule r
            on r.cik = h.cik and r.source = 'heading' and r.text_key = h.text_key
            and {{ class_text_rule_in_force('r', 'h.report_date') }}
            and {{ class_text_rule_fires('r', 'null::varchar') }}
    )

    , lead_category as (
        -- the nearest heading that states a category (ruling 18)
        select accession, context_id, category as lead_category
        from (
            select *, row_number() over (partition by accession, context_id order by heading_rank, rule_id) as rn
            from heading_rule where category is not null
        )
        where rn = 1
    )

    , heading_flagged as (
        select hr.*
            , coalesce(hr.category is not null and lc.lead_category is not null and hr.category <> lc.lead_category
                       and not coalesce(ph.parent = lc.lead_category or pl.parent = hr.category, false), false) as is_superseded
        from heading_rule hr
        left join lead_category lc on lc.accession = hr.accession and lc.context_id = hr.context_id
        left join cat_seed ph on ph.value = hr.category
        left join cat_seed pl on pl.value = lc.lead_category
    )

    , heading_long as (
        select accession, context_id, heading_rank, distance_rows, rule_id, rule_key, f.field, f.value, false as is_superseded
        from heading_flagged
        cross join lateral (values ('category', category), ('lien', lien), ('instrument_type', instrument_type)
                                 , ('issuer_kind', issuer_kind)) f(field, value)
        where f.value is not null and not is_superseded
    )

    , heading_ranked as (
        select *, row_number() over (partition by accession, context_id, field order by heading_rank, rule_id) = 1 as is_lead
        from heading_long
        union all
        -- a superseded section heading: listed (its category only), gives nothing
        select accession, context_id, heading_rank, distance_rows, rule_id, rule_key, 'category', category, true, false
        from heading_flagged where is_superseded
    )

    , text_keyed as (
        -- the key is computed before the join (an expression in the join condition is not hashed)
        {% for src, rel in [('cell', cell), ('label', label)] %}
        select '{{ src }}' as source, p.accession, p.context_id, p.cik, p.report_date
            , {{ class_text_key_instrument('t.text') }} as text_key
        from p
        join {{ rel }} t on t.accession = p.accession and t.context_id = p.context_id
        where t.text is not null and trim(t.text) <> ''
        {% if not loop.last %}union all{% endif %}
        {% endfor %}
    )

    , text_rule as (
        select t.source, t.accession, t.context_id, r.rule_id, r.rule_key
            , r.category, r.lien, r.instrument_type, r.issuer_kind
        from text_keyed t
        left join lead_category hc on hc.accession = t.accession and hc.context_id = t.context_id
        join rule r
            on r.cik = t.cik and r.source = 'instrument_text' and r.text_key = t.text_key
            and {{ class_text_rule_in_force('r', 't.report_date') }}
            and {{ class_text_rule_fires('r', 'hc.lead_category') }}
    )

    , text_long as (
        select source, accession, context_id, rule_id, rule_key, f.field, f.value
        from text_rule
        cross join lateral (values ('category', category), ('lien', lien), ('instrument_type', instrument_type)
                                 , ('issuer_kind', issuer_kind)) f(field, value)
        where f.value is not null
    )

    select p.accession, p.context_id, p.cik, p.report_date, s.source, s.field, s.value, s.rule_id, s.rule_key
        , s.heading_rank, s.heading_distance, s.is_lead, s.is_superseded
    from p
    join (
        select 'heading' as source, accession, context_id, field, value, rule_id, rule_key, heading_rank
            , distance_rows as heading_distance, is_lead, is_superseded
        from heading_ranked
        union all
        select source, accession, context_id, field, value, rule_id, rule_key, null::bigint, null::integer, true, false
        from text_long
    ) s on s.accession = p.accession and s.context_id = p.context_id
)
{% endmacro %}

{% macro class_text_read(pos, cell, heading, label) %}
(
    with src as (
        select * from {{ class_text_sources(pos, cell, heading, label) }}
    )

    , cat_seed as (
        select value, parent, takes_lien, nullif(trim(fund_vehicle_category), '') as fund_vehicle_category
        from {{ ref('class_category') }}
    )

    , page_fund_vehicle as (
        -- positions where a PAGE text, the cell or a non-superseded heading and not the label, states the issuer kind fund_vehicle
        -- (owner ruling of 2026-11-30, HANDOFF ruling 56)
        select distinct accession, context_id
        from src
        where field = 'issuer_kind' and value = 'fund_vehicle' and source in ('cell', 'heading') and not is_superseded
    )

    , p as (
        select accession, context_id, cik, report_date, is_published, coalesce(is_cash, false) as is_cash from {{ pos }}
    )

    , fields as (
        select p.*, f.field
        from p cross join (values ('category'), ('lien'), ('instrument_type'), ('issuer_kind')) f(field)
    )

    , led as (
        -- one value per position, field and source: the lead heading, the cell, the label (superseded headings excluded)
        select accession, context_id, field
            , any_value(value) filter (where source = 'heading' and is_lead) as h_value
            , any_value(rule_id) filter (where source = 'heading' and is_lead) as h_rule_id
            , any_value(rule_key) filter (where source = 'heading' and is_lead) as h_rule_key
            , any_value(heading_distance) filter (where source = 'heading' and is_lead) as h_distance
            , any_value(value) filter (where source = 'cell') as c_value
            , any_value(rule_id) filter (where source = 'cell') as c_rule_id
            , any_value(rule_key) filter (where source = 'cell') as c_rule_key
            , any_value(value) filter (where source = 'label') as l_value
            , any_value(rule_id) filter (where source = 'label') as l_rule_id
            , any_value(rule_key) filter (where source = 'label') as l_rule_key
        from src
        where not is_superseded
        group by all
    )

    , joined as (
        select f.*, l.h_value, l.h_rule_id, l.h_rule_key, l.h_distance, l.c_value, l.c_rule_id, l.c_rule_key
            , l.l_value, l.l_rule_id, l.l_rule_key
            , case when f.field = 'category' then ph.parent end as h_parent
            , case when f.field = 'category' then pc.parent end as c_parent
        from fields f
        left join led l on l.accession = f.accession and l.context_id = f.context_id and l.field = f.field
        left join cat_seed ph on ph.value = l.h_value
        left join cat_seed pc on pc.value = l.c_value
    )

    , decided as (
        -- the page (and role) value of each field before the label fallback and the lien gate
        select *
            , case
                when h_value is not null and c_value is not null then
                    case when h_value = c_value then 'agree'
                         when field = 'category' and (c_parent = h_value or h_parent = c_value) then 'refined'
                         else 'differ' end
                when h_value is not null or c_value is not null then 'one_source'
                when field = 'category' and is_cash then 'one_source'
                else 'no_value'
              end as status0
            -- which source leads: the cell for instrument_type, and for a refined category whose child is the cell's
            , case
                when h_value is null and c_value is null then case when field = 'category' and is_cash then 'role' end
                when c_value is null then 'heading'
                when h_value is null then 'cell'
                when field = 'instrument_type' then 'cell'
                when field = 'category' and c_parent = h_value then 'cell'
                else 'heading'
              end as source0
        from joined
    )

    , valued as (
        select *
            , case source0 when 'heading' then h_value when 'cell' then c_value when 'role' then 'cash' end as value0
            , case source0 when 'heading' then h_rule_id when 'cell' then c_rule_id end as rule_id0
            , case source0 when 'heading' then h_rule_key when 'cell' then c_rule_key when 'role' then 'role' end as rule_key0
            , case when h_value is not null and c_value is not null then
                case source0 when 'heading' then 'cell' else 'heading' end end as other_source
        from decided
    )

    , pos_category as (
        -- the page category (cell or heading, not the role) and the label's category, for the label guard (ruling 16)
        select v.accession, v.context_id
            , case when v.source0 in ('heading', 'cell') then v.value0 end as page_category
            , v.l_value as label_category
        from valued v
        where v.field = 'category'
    )

    , labelled as (
        select v.*
            , coalesce(pc.page_category is null or pc.label_category is null or pc.label_category = pc.page_category
                       or sl.parent = pc.page_category or sp.parent = pc.label_category, false) as label_guard_ok
        from valued v
        join pos_category pc on pc.accession = v.accession and pc.context_id = v.context_id
        left join cat_seed sl on sl.value = pc.label_category
        left join cat_seed sp on sp.value = pc.page_category
    )

    , fallen as (
        select *
            , value0 is null and l_value is not null and label_guard_ok as label_used
            , value0 is null and l_value is not null and not label_guard_ok as label_blocked
        from labelled
    )

    , resolved0 as (
        select *
            , case when label_used then l_value else value0 end as value_read
            , case when label_used then 'label' else source0 end as source1
            , case when label_used then l_rule_id else rule_id0 end as rule_id1
            , case when label_used then l_rule_key else rule_key0 end as rule_key1
            , case when label_used then 'label_only' else status0 end as status1
        from fallen
    )

    , resolved as (
        -- the fund-vehicle step (owner ruling of 2026-11-30, HANDOFF ruling 56): where a page source states the issuer kind
        -- fund_vehicle, a category with a fund_vehicle_category in seed class_category (the ownership categories of the equity family)
        -- is published as that value (fund_interest). Source, status and rule stay those of the reading that gave the ownership
        -- category; fund_vehicle_step_from keeps that category; the grade is untested (no page source states fund_interest itself).
        -- Ruling 57 (owner 2026-11-30): debt_security of a fund vehicle is stepped too (seed column); a loan or debt_unspecified keeps
        -- its category (controller's boundary). The lien gate below then blocks the printed lien and holds it (lien_without_debt).
        select r.*
            , case when r.field = 'category' and fv.accession is not null and cs.fund_vehicle_category is not null
                   then r.value_read end as fund_vehicle_step_from
            , case when r.field = 'category' and fv.accession is not null and cs.fund_vehicle_category is not null
                   then cs.fund_vehicle_category else r.value_read end as value1
        from resolved0 r
        left join page_fund_vehicle fv on fv.accession = r.accession and fv.context_id = r.context_id
        left join cat_seed cs on cs.value = r.value_read
    )

    , category_value as (
        select v.accession, v.context_id, v.value1 as category, v.rule_key1 as category_rule_key, v.rule_id1 as category_rule_id
            , cs.takes_lien
        from resolved v left join cat_seed cs on cs.value = v.value1
        where v.field = 'category'
    )

    , gated as (
        select v.*, cv.category as published_category, cv.category_rule_id, cv.category_rule_key
            , v.field = 'lien' and not coalesce(cv.takes_lien, false) as lien_blocked
        from resolved v
        join category_value cv on cv.accession = v.accession and cv.context_id = v.context_id
    )

    , conflict as (
        -- farther non-superseded class headings that state a different value for the field, neither the parent of the other
        -- list_sort (totals T12): list(distinct ...) gives no fixed order between builds; sorted, a row-by-row snapshot is stable
        select s.accession, s.context_id, s.field
            , list_sort(list(distinct {'value': s.value, 'rule_id': s.rule_id, 'rule_key': s.rule_key, 'distance': s.heading_distance}))
                as conflicts
        from src s
        join src l on l.accession = s.accession and l.context_id = s.context_id and l.field = s.field
            and l.source = 'heading' and l.is_lead
        left join cat_seed ps on ps.value = s.value
        left join cat_seed pl on pl.value = l.value
        where s.source = 'heading' and not s.is_lead and not s.is_superseded and s.value <> l.value
          and not coalesce(s.field = 'category' and (ps.parent = l.value or pl.parent = s.value), false)
        group by all
    )

    , superseded as (
        -- superseded section headings, listed on the category row (ruling 18)
        select accession, context_id, 'category' as field
            , list_sort(list(distinct {'value': value, 'rule_id': rule_id, 'rule_key': rule_key, 'distance': heading_distance}))
                as superseded
        from src
        where is_superseded
        group by all
    )

    , outp as (
        select g.accession, g.context_id, g.cik, g.report_date, g.is_published, g.is_cash, g.field
            , case when g.lien_blocked then null else g.value1 end as value
            , case when g.lien_blocked then null else g.source1 end as source
            , case when g.lien_blocked or g.value1 is null then null
                   when g.status1 = 'agree' and g.fund_vehicle_step_from is null then 'checked' else 'untested' end as grade
            , case when g.lien_blocked then null else g.rule_id1 end as rule_id
            , case when g.lien_blocked then null else g.rule_key1 end as rule_key
            , case when g.lien_blocked then 'not_compared' else g.status1 end as status
            , case when g.lien_blocked then null when g.other_source = 'cell' then g.c_value
                   when g.other_source = 'heading' then g.h_value end as other_value
            , case when g.lien_blocked then null else g.other_source end as other_source
            , case when g.lien_blocked then null when g.other_source = 'cell' then g.c_rule_id
                   when g.other_source = 'heading' then g.h_rule_id end as other_rule_id
            , g.h_value as heading_value, g.h_rule_id as heading_rule_id, g.h_distance as heading_distance
            , g.c_value as cell_value, g.c_rule_id as cell_rule_id
            , g.l_value as label_value, g.l_rule_id as label_rule_id, g.l_rule_key as label_rule_key
            , g.h_rule_key as heading_rule_key, g.c_rule_key as cell_rule_key
            , g.published_category, g.category_rule_id, g.category_rule_key
            , g.label_blocked
            , g.fund_vehicle_step_from
            , c.conflicts
            , s.superseded
        from gated g
        left join conflict c on c.accession = g.accession and c.context_id = g.context_id and c.field = g.field
        left join superseded s on s.accession = g.accession and s.context_id = g.context_id and s.field = g.field
    )

    , checked as (
        -- where the fund-vehicle step fired, the label's category is compared through the same step (its fund_vehicle_category)
        select o.*
            , case when o.value is null or o.source not in ('cell', 'heading') or o.label_value is null then null
                   when o.label_value = o.value then 'agree'
                   when o.fund_vehicle_step_from is not null and pl.fund_vehicle_category = o.value then 'agree'
                   when o.field = 'category' and (pl.parent = o.value or pv.parent = o.label_value) then 'refines'
                   when o.status = 'differ' and o.label_value = o.other_value then 'agrees_with_other_source'
                   else 'differ' end as label_check
        from outp o
        left join cat_seed pl on pl.value = o.label_value and o.field = 'category'
        left join cat_seed pv on pv.value = o.value and o.field = 'category'
    )

    , with_held as (
    select c.*
        -- every value held beside the field, with the constraint that blocked it and the rule of the published value it stands against
        , list_filter([
            case when c.status = 'differ' and c.field = 'instrument_type'
                 then {'constraint_name': 'cell_differs_from_heading', 'held_value': c.heading_value, 'held_source': 'heading'
                       , 'held_rule_id': c.heading_rule_id, 'held_rule_key': c.heading_rule_key, 'against_rule_key': c.rule_key} end
            , case when c.status = 'differ' and c.field <> 'instrument_type'
                 then {'constraint_name': 'cell_differs_from_heading', 'held_value': c.cell_value, 'held_source': 'cell'
                       , 'held_rule_id': c.cell_rule_id, 'held_rule_key': c.cell_rule_key, 'against_rule_key': c.rule_key} end
            , case when c.status = 'not_compared' and c.heading_value is not null
                 then {'constraint_name': 'lien_without_debt', 'held_value': c.heading_value, 'held_source': 'heading'
                       , 'held_rule_id': c.heading_rule_id, 'held_rule_key': c.heading_rule_key
                       , 'against_rule_key': coalesce(c.category_rule_key, 'none')} end
            , case when c.status = 'not_compared' and c.cell_value is not null
                 then {'constraint_name': 'lien_without_debt', 'held_value': c.cell_value, 'held_source': 'cell'
                       , 'held_rule_id': c.cell_rule_id, 'held_rule_key': c.cell_rule_key
                       , 'against_rule_key': coalesce(c.category_rule_key, 'none')} end
            , case when c.label_check = 'differ'
                 then {'constraint_name': 'label_differs', 'held_value': c.label_value, 'held_source': 'label'
                       , 'held_rule_id': c.label_rule_id, 'held_rule_key': c.label_rule_key, 'against_rule_key': c.rule_key} end
            , case when c.label_blocked
                 then {'constraint_name': 'label_contradicts_page', 'held_value': c.label_value, 'held_source': 'label'
                       , 'held_rule_id': c.label_rule_id, 'held_rule_key': c.label_rule_key
                       , 'against_rule_key': coalesce(c.category_rule_key, 'none')} end
            , case when c.field = 'category' and c.is_cash and c.source in ('cell', 'heading') and c.value <> 'cash'
                 then {'constraint_name': 'cash_text_differs', 'held_value': 'cash', 'held_source': 'role'
                       , 'held_rule_id': null::varchar, 'held_rule_key': 'role', 'against_rule_key': c.rule_key} end
          ], x -> x is not null)
          || coalesce(list_transform(c.conflicts, x -> {'constraint_name': 'heading_conflict', 'held_value': x.value
                       , 'held_source': 'heading', 'held_rule_id': x.rule_id, 'held_rule_key': x.rule_key
                       , 'against_rule_key': c.heading_rule_key}), [])
          || coalesce(list_transform(c.superseded, x -> {'constraint_name': 'superseded_section_heading', 'held_value': x.value
                       , 'held_source': 'heading', 'held_rule_id': x.rule_id, 'held_rule_key': x.rule_key
                       , 'against_rule_key': coalesce(c.heading_rule_key, 'none')}), []) as held
    from checked c
    )

    -- held_summary: the held values as 'constraint:value' sorted and joined with ';' (null where none), for reading and unit cases
    select *, nullif(array_to_string(list_sort(list_transform(held, x -> x.constraint_name || ':' || x.held_value)), ';'), '') as held_summary
    from with_held
)
{% endmacro %}

{#
  class_read_side_inputs(): the four inputs of the READ side, as CTEs (pos, cell, heading, label), shared by int_text_class_source and
  int_text_class_read so the two read the same things. Positions: published before corrections (int_source_row is_published; is_cash
  is the row's cash flag). cell: the page's instrument text of the name read (int_text_name_read, part instrument_text, source page:
  a label value the name read published where the page had none is a label, not a page source). heading: int_position_heading.
  label: the label's instrument part (int_label_part). Nothing here reads a correction.
#}
{% macro class_read_side_inputs() %}
pos as (
    select accession, context_id, cik, report_date, is_published, is_cash
    from {{ ref('int_source_row') }}
    where is_published
)

, cell as (
    select accession, context_id, value as text
    from {{ ref('int_text_name_read') }}
    where part = 'instrument_text' and source = 'page' and is_published
)

, heading as (
    select accession, context_id, heading_rank, distance_rows, text
    from {{ ref('int_position_heading') }}
    where is_published
)

, label as (
    select accession, context_id, text
    from {{ ref('int_label_part') }}
    where part = 'instrument_text'
)
{% endmacro %}

{#
  class_text_rule_key(r): the stable key of a class_text rule (alias r of int_class_text_rule), used in finding ids (fix round 1, ruling
  20): md5 of fund, source, text key, dates and the rule's mapped values (category, lien, instrument_type, issuer_kind, under_category
  sorted). Not its rule_id, evidence, note or unsure_other: a rule that changes only those keeps its key; a remapped text gets a new one.
  Cases: tests/class_text_rule_key_cases.sql.
#}
{% macro class_text_rule_key(r) %}
md5({{ r }}.cik || '|' || {{ r }}.source || '|' || {{ r }}.text_key || '|' || coalesce(cast({{ r }}.valid_from as varchar), '-')
    || '|' || coalesce(cast({{ r }}.valid_to as varchar), '-') || '|' || coalesce({{ r }}.category, '-') || '|' || coalesce({{ r }}.lien, '-')
    || '|' || coalesce({{ r }}.instrument_type, '-') || '|' || coalesce({{ r }}.issuer_kind, '-')
    || '|' || coalesce(array_to_string(list_sort({{ r }}.under_category), ','), '-'))
{% endmacro %}
