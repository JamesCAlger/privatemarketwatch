-- Text slice I task I5b: macro company_name_key against expected keys. Reads no model (runs in the CI fixture too). Fails on any
-- row: a case whose key differs from the expected one. 'real' cases are keys that production's cache holds for that name's
-- company (data/output/company_gics_cache.csv, scripts/text/q_i5b_9_legal_form_pairs.sql); 'rule' cases are read off
-- pipeline/gics_classification.py _normalize_company_name by hand (no Python is run).
with cases as (
    select * from (values
        ('real', 'Aegion Corporation', 'aegion'),
        ('real', 'Aegion Corp.', 'aegion'),
        ('real', 'Acrisure, LLC', 'acrisure'),
        ('real', 'Amerilife Holdings, LLC', 'amerilife'),                     -- two passes: ', llc' then ' holdings'
        ('real', 'Atlas Securitized Products Funding 2, L.P.', 'atlas securitized products funding 2'),
        ('real', 'Becton Dickinson & Co.', 'becton dickinson &'),
        ('real', 'Bally''s Corp.', 'bally''s'),
        ('real', 'Calpine, Corp.', 'calpine'),
        ('real', 'Berlin Packaging LLC', 'berlin packaging'),
        -- a legal word ending in a full stop is never removed (Python's \b after it fails at the end): kept apart from the line above
        ('real', 'Berlin Packaging L.L.C.', 'berlin packaging l.l.c'),
        ('real', 'Altice France S.A.', 'altice france s.a'),
        ('rule', 'Contabo Finco S.A.R.L.', 'contabo finco s.a.r.l'),
        -- the legal word is not at the end: nothing removed, only the case
        ('real', 'Turing Holdco, Inc. 1', 'turing holdco, inc. 1'),
        ('rule', 'DTT ENTERPRISES, LLC', 'dtt'),                              -- ', llc' then ' enterprises'
        ('rule', 'HAH Group Holding Company Inc', 'hah group'),               -- three passes only: 'group' stays
        ('rule', 'Acme,Inc', 'acme'),                                         -- comma, no space
        ('rule', 'Acme , Inc', 'acme'),
        ('rule', 'Acme Corp.,', 'acme corp'),                                 -- the comma blocks the pattern; rstrip removes ',' and '.'
        ('rule', 'Acme Co. -', 'acme co. '),                                  -- rstrip uncovers a space, which stays
        ('rule', '  Acme   Widgets   Inc  ', 'acme widgets'),
        ('rule', 'Acme' || chr(160) || 'Widgets' || chr(160) || 'Inc', 'acme widgets'),   -- no-break space is white space in Python
        -- FALSE POSITIVES: a legal word inside a longer word is not removed
        ('rule', 'Disco', 'disco'),
        ('rule', 'Fooinc', 'fooinc'),
        ('rule', 'Caf' || chr(233) || 'ag', 'caf' || chr(233) || 'ag'),     -- e-acute is a word character in Python: no boundary
        ('rule', 'Caf' || chr(233) || ' AG', 'caf' || chr(233)),
        ('rule', 'Inc.', null),
        ('rule', null, null)
    ) t(kind, name, expected)
)
select kind, name, expected, {{ company_name_key('name') }} as got
from cases
where {{ company_name_key('name') }} is distinct from expected
