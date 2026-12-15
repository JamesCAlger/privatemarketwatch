-- Slice 6 S5 (2026-12-15): seed industry_heading_kind_fill names a bucket exactly for the kinds that may not be filled, so that every
-- row a kind stops from being filled is reported under a named bucket and no fillable kind carries one. Returns one row per problem.
-- Error.
select kind, may_fill, bucket_label
from {{ ref('industry_heading_kind_fill') }}
where (not may_fill and nullif(trim(bucket_label), '') is null)
   or (may_fill and bucket_label is not null)
