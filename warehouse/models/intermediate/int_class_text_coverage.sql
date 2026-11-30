-- Text slice C task C3 (2026-11-29): how the class vocabulary covers the printed texts. One row per (cik, source, text_key).
--
-- Population: positions published after corrections (int_row_corrected.is_published), all quarters. Texts:
--   instrument_text  the published instrument text of the position (int_name_corrected, field instrument_text, after
--                    corrections), keyed by macro class_text_key_instrument. A position with no instrument text has no row.
--   heading          the heading texts above the position (int_position_heading, every level), keyed by macro
--                    class_text_key_heading, a position counted once per key. Only heading keys that some class_text rule names
--                    are listed here: a heading text that states no class needs no rule (an industry, a brand, an affiliation
--                    group); heading texts that hold a class word and have no rule are listed by int_class_text_screen.
-- An issuer name is never a text here: a rule matches instrument texts and headings only.
--
-- Per position and text: the rules of the fund, source and key in force at the report date (macro class_text_rule_in_force).
-- unconditional = rules with no under_category. A position is
--   unmapped   no rule in force;
--   conflict   two unconditional rules, an unconditional and a conditional one, or conditional rules whose conditions share a
--              category (the rules overlap: test class_text_rule_overlap also checks this on the rules alone);
--   mapped     otherwise (one unconditional rule, or conditional rules with disjoint conditions: outside every condition the
--              text states nothing, which is a decision of the rule, not a gap).
-- status of a text: no_text (a rule names it, no published position prints it), conflict, unmapped (some position), mapped.
-- rules_dead: rules of the key that are in force for none of its positions (a dead rule; test class_text_dead_rule).
-- Agreement of a rule with production is not looked at here; nothing here says a mapping is right.
with pos as (
    select cik, accession, context_id, report_date
    from {{ ref('int_row_corrected') }}
    where is_published
)

, rule as (
    select * from {{ ref('int_class_text_rule') }}
)

, instrument as (
    select p.cik, p.report_date, p.accession, p.context_id, 'instrument_text' as source
        , {{ class_text_key_instrument('n.value') }} as text_key, n.value as text_printed
    from pos p
    join {{ ref('int_name_corrected') }} n
        on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'instrument_text' and n.is_published and n.value is not null and trim(n.value) <> ''
)

, heading as (
    select p.cik, p.report_date, p.accession, p.context_id, 'heading' as source
        , {{ class_text_key_heading('h.text') }} as text_key, min(h.text) as text_printed
    from pos p
    join {{ ref('int_position_heading') }} h on h.accession = p.accession and h.context_id = p.context_id
    group by all
)

, txt as (
    select * from instrument
    union all
    select hd.* from heading hd
    where exists (select 1 from rule r where r.cik = hd.cik and r.source = 'heading' and r.text_key = hd.text_key)
)

, per_position as (
    select t.cik, t.source, t.text_key, t.accession, t.context_id, t.report_date, t.text_printed
        , count(r.rule_id) filter (where r.under_category is null) as n_unconditional
        , count(r.rule_id) filter (where r.under_category is not null) as n_conditional
        , coalesce(sum(len(r.under_category)), 0) as condition_values
        , coalesce(len(list_distinct(flatten(list(r.under_category) filter (where r.under_category is not null)))), 0)
            as condition_values_distinct
    from txt t
    left join rule r
        on r.cik = t.cik and r.source = t.source and r.text_key = t.text_key
        and {{ class_text_rule_in_force('r', 't.report_date') }}
    group by all
)

, classified as (
    select *
        , case
            when n_unconditional + n_conditional = 0 then 'unmapped'
            when n_unconditional > 1 or (n_unconditional = 1 and n_conditional > 0)
                or condition_values_distinct < condition_values then 'conflict'
            else 'mapped'
          end as position_status
    from per_position
)

, by_text as (
    select cik, source, text_key
        , mode(text_printed order by text_printed) as text_printed_seen
        , count(*) as positions
        , count(*) filter (where position_status = 'unmapped') as positions_unmapped
        , count(*) filter (where position_status = 'conflict') as positions_conflict
        , min(report_date) as first_quarter
        , max(report_date) as last_quarter
    from classified
    group by all
)

, rule_use as (
    select r.rule_id, r.cik, r.source, r.text_key, count(t.accession) as positions
    from rule r
    left join txt t
        on t.cik = r.cik and t.source = r.source and t.text_key = r.text_key
        and {{ class_text_rule_in_force('r', 't.report_date') }}
    group by all
)

, by_rule_key as (
    select cik, source, text_key, count(*) as rules, count(*) filter (where positions = 0) as rules_dead
        , min(rule_id) filter (where positions = 0) as dead_rule_id_example
    from rule_use
    group by all
)

select
    coalesce(t.cik, k.cik) as cik
    , coalesce(t.source, k.source) as source
    , coalesce(t.text_key, k.text_key) as text_key
    , t.text_printed_seen
    , coalesce(t.positions, 0) as positions
    , coalesce(t.positions_unmapped, 0) as positions_unmapped
    , coalesce(t.positions_conflict, 0) as positions_conflict
    , t.first_quarter
    , t.last_quarter
    , coalesce(k.rules, 0) as rules
    , coalesce(k.rules_dead, 0) as rules_dead
    , k.dead_rule_id_example
    , case
        when t.text_key is null then 'no_text'
        when t.positions_conflict > 0 then 'conflict'
        when t.positions_unmapped > 0 then 'unmapped'
        else 'mapped'
      end as status
from by_text t
full outer join by_rule_key k on k.cik = t.cik and k.source = t.source and k.text_key = t.text_key
