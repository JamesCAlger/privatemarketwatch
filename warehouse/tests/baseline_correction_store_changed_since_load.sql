-- A corrections file (stg_correction_store_drift) that differs from the one the readings loader read: the loaded
-- corrections are stale. Run load_readings.ps1 and build again. Ceiling 0, error.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['correction_store_changed_since_load']) }}
select file_name, loaded_sha256, current_sha256
from {{ ref('stg_correction_store_drift') }}
where changed
