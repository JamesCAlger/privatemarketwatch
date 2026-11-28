-- Text slice L task L6: a name bundle stays small enough for one request. Ceiling 15000 characters (about 4,700 tokens at 3.2 characters a token):
-- 12 label cores of at most 300 characters with their fields (about 6,500), 6 negative cores (1,800), up to 8 headings (2,400), the fund's rules
-- (the longest pattern seen is under 1,200 characters; two rules fit) and the fixed text (about 900). Measured largest 4,759 on 2026-11-28
-- (scripts/text/q_l6_bundle_sizes.sql). A bundle above the ceiling means a rule or a label grew far beyond what the caps allow: look before sending.
select unit_key, bundle_chars
from {{ ref('int_text_name_bundle') }}
where bundle_chars > 15000
