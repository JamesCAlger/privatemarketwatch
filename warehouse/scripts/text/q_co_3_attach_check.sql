-- Owner rulings of 2026-11-30: the base snapshot (a copy of target/warehouse.duckdb at 21c615b6, taken before any change) attaches
-- read-only beside the live build; every q_co_ old -> new query reads it as base.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
select (select count(*) from base.main.int_class_position) as base_positions, (select count(*) from main.int_class_position) as live_positions
