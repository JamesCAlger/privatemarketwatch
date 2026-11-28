-- Text slice L task L6 (2026-11-28), check (b): every label of the unit under the proposed pattern. One row per (run_id, unit_key, run_order,
-- core) for every usable proposal and every DISTINCT core of its unit (int_text_name_unit_member).
-- fits         the pattern matches the core in full.
-- rebuilds     the core fits, has at least one part, and the text between parts holds only white space and the separators the proposal
--              declares (macro label_part_rebuild_problems, the macro of tests/int_label_part_rebuild.sql, on the parts located one after
--              the other in the core exactly as int_label_part locates them). True by construction except for a part that drops characters.
-- p_issuer, p_instrument_text, p_rate_text, p_maturity_text   the parts' texts as the pattern cuts them (null: no such part or empty).
-- Consistency with the pattern: not evidence that the cut is in the right place (two different cuts can both rebuild).
with recursive rule as (
    select run_id, unit_key, run_order, pattern, parts, separators
    from {{ ref('int_text_name_proposal_rule') }}
    where usable
)

, unit_core as (
    select distinct m.unit_key, m.core
    from {{ ref('int_text_name_unit_member') }} m
)

, cand as (
    select r.*, c.core, regexp_full_match(c.core, r.pattern) as fits
    from rule r
    join unit_core c on c.unit_key = r.unit_key
)

, slot as (
    select run_id, unit_key, run_order, core, pattern, parts, unnest(range(1, len(parts) + 1)) as idx
    from cand
    where fits
)

, grp as (
    select run_id, unit_key, run_order, core, parts[idx] as part, idx
        , nullif({{ label_group('core', 'pattern', 'idx') }}, '') as txt
    from slot
)

, seq as (
    select *, row_number() over (partition by run_id, unit_key, run_order, core order by idx) as n
    from grp
    where txt is not null
)

, loc as (
    select run_id, unit_key, run_order, core, n, part, txt
        , strpos(core, txt) as cs
        , case when strpos(core, txt) > 0 then strpos(core, txt) + length(txt) - 1 end as ce
    from seq
    where n = 1
    union all
    select s.run_id, s.unit_key, s.run_order, s.core, s.n, s.part, s.txt
        , case when p.ce is not null and strpos(substr(s.core, p.ce + 1), s.txt) > 0
               then p.ce + strpos(substr(s.core, p.ce + 1), s.txt) end
        , case when p.ce is not null and strpos(substr(s.core, p.ce + 1), s.txt) > 0
               then p.ce + strpos(substr(s.core, p.ce + 1), s.txt) + length(s.txt) - 1 end
    from loc p
    join seq s on s.run_id = p.run_id and s.unit_key = p.unit_key and s.run_order = p.run_order and s.core = p.core and s.n = p.n + 1
)

, problem as (
    {{ label_part_rebuild_problems(
        "select run_id || '|' || unit_key || '|' || run_order as accession, core as context_id, core as label, separators from cand where fits",
        "select run_id || '|' || unit_key || '|' || run_order as accession, core as context_id, part, txt as text, cs as part_start, ce as part_end, null::varchar as lead_text from loc where cs is not null"
    ) }}
)

, parts_text as (
    select run_id, unit_key, run_order, core
        , max(txt) filter (where part = 'issuer') as p_issuer
        , max(txt) filter (where part = 'instrument_text') as p_instrument_text
        , max(txt) filter (where part = 'rate_text') as p_rate_text
        , max(txt) filter (where part = 'maturity_text') as p_maturity_text
        , bool_or(cs is null) as lost_a_part
    from loc
    group by 1, 2, 3, 4
)

select
    c.run_id, c.unit_key, c.run_order, c.core, c.fits
    , c.fits and pr.accession is null and coalesce(not pt.lost_a_part, false) as rebuilds
    , pt.p_issuer, pt.p_instrument_text, pt.p_rate_text, pt.p_maturity_text
from cand c
left join problem pr on pr.accession = c.run_id || '|' || c.unit_key || '|' || c.run_order and pr.context_id = c.core
left join parts_text pt on pt.run_id = c.run_id and pt.unit_key = c.unit_key and pt.run_order = c.run_order and pt.core = c.core
