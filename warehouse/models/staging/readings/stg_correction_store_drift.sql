-- One row per file of the warehouse's corrections store (var corrections_dir; slice 7), on either side: hashed when this
-- view is read, and as the readings loader recorded it (manifest key correction_store_sha256). changed: edited, added or
-- removed since the load, so the loaded corrections are stale; run load_readings.ps1 again. Files of funds out of scope
-- are left out. Hashes are text hashes (CRLF read as LF), the loader's store.text_sha256.
with current_file as (
    select
        regexp_extract(filename, '([^/\\]+)$', 1) as file_name
        , sha256(replace(content, chr(13) || chr(10), chr(10))) as sha256
    from read_text('{{ var("corrections_dir") }}/*.csv')
)

, in_scope as (
    select * from current_file
    where file_name = '_rules.csv' or replace(file_name, '.csv', '') in (select cik from {{ ref('stg_v05_scope') }})
)

, recorded as (
    select k as file_name, json_extract_string(m.content, '$.correction_store_sha256."' || k || '"') as sha256
    from read_text('{{ var("readings_dir") }}/_manifest.json') m
    cross join unnest(coalesce(json_keys(m.content, '$.correction_store_sha256'), [])) as u(k)
)

select
    coalesce(c.file_name, r.file_name) as file_name
    , r.sha256 as loaded_sha256
    , c.sha256 as current_sha256
    , r.sha256 is distinct from c.sha256 as changed
from in_scope c
full outer join recorded r on r.file_name = c.file_name
