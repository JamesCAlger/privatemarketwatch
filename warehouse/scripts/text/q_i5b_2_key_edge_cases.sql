-- Slice I task I5b: cache keys and published issuers that production's Python could read differently from the SQL macro
-- company_name_key. (a) cache keys pandas reads as missing by default (production loads the cache with pd.read_csv(dtype=str),
-- so such a key becomes the text 'nan' in production's lookup); (b) issuers and keys holding characters the macro cannot
-- treat as Python does: dotless i or long s (Python's IGNORECASE folds them to i and s), a capital dotted I (Python's lower()
-- gives two characters), a non-ASCII letter or digit straight before a legal-form word at the end (word boundary). Read only.
with c as (
    select company_name_norm as k from read_csv('../data/output/company_gics_cache.csv', header = true, all_varchar = true)
)
, i as (select distinct issuer as k from main.int_industry_read where issuer is not null)
select 'cache_key_pandas_missing' as measure, count(*) as n, string_agg(k, ' | ') as examples from c
    where k in ('#N/A', '#N/A N/A', '#NA', '-1.#IND', '-1.#QNAN', '-NaN', '-nan', '1.#IND', '1.#QNAN', '<NA>', 'N/A', 'NA',
                'NULL', 'NaN', 'None', 'n/a', 'nan', 'null')
union all select 'cache_key_dotless_i_long_s_dotted_I', count(*), string_agg(k, ' | ') from c where regexp_matches(k, '[ıſİ]')
union all select 'issuer_dotless_i_long_s_dotted_I', count(*), string_agg(k, ' | ') from i where regexp_matches(k, '[ıſİ]')
union all select 'issuer_non_ascii_alnum_before_legal_word', count(*), string_agg(k, ' | ') from i
    where regexp_matches(lower(k), '[^\x00-\x7f]\.?(llc|inc|incorporated|corp|corporation|ltd|limited|lp|co|company|holdings|holding|group|enterprises?|plc|ag|gmbh|international|intl)\.?\s*$')
union all select 'issuer_non_ascii_whitespace', count(*), string_agg(k, ' | ') from i
    where regexp_matches(k, '[\x{0b}\x{1c}-\x{1f}\x{85}\p{Z}]') and regexp_matches(k, '[^ ]') and regexp_matches(k, '[\x{0b}\x{1c}-\x{1f}\x{85}\x{a0}\x{1680}\x{2000}-\x{200a}\x{2028}\x{2029}\x{202f}\x{205f}\x{3000}]')
union all select 'issuer_embedded_newline', count(*), string_agg(k, ' | ') from i where regexp_matches(k, '[\n\r]')
