-- Text slice L task L3 fix round 1: the rebuild check (macro label_part_rebuild_problems) on invented parts. Returns every
-- label whose verdict is not the expected one. Ceiling 0.
--   g1 "Acme, Loan"                    parts Acme [1,4], Loan [7,10]; the gap ", " holds a declared separator: passes.
--   g2 "Acme Holdings, Loan"           a part DROPS characters (issuer "Acme" ends at 4, the name runs on): the gap
--                                      " Holdings, " holds more than separators: fails (the case the check can catch).
--   g3 "Acme | Non-Affiliated Issuer"  the affiliation part has the lead "| ": passes. FALSE-POSITIVE GUARD: the pipe
--                                      is no declared separator of the rule, only the part's lead.
--   g4 "Acme | Other"                  the same gap with no lead: fails (a pipe that is no declared separator or lead).
--   g5 "Acme Corp"                     the last part ends early; the tail " Corp" holds more than separators: fails.
--   g6 "Acme"                          a part whose text is not what the label holds ("Acmx"): fails, rebuild differs.
{% set lab_sql %}
    select * from (values
        ('A', 'g1', 'Acme, Loan', [',']),
        ('A', 'g2', 'Acme Holdings, Loan', [',']),
        ('A', 'g3', 'Acme | Non-Affiliated Issuer', [',']),
        ('A', 'g4', 'Acme | Other', [',']),
        ('A', 'g5', 'Acme Corp', [',']),
        ('A', 'g6', 'Acme', [','])
    ) t(accession, context_id, label, separators)
{% endset %}
{% set parts_sql %}
    select * from (values
        ('A', 'g1', 'issuer', 'Acme', 1, 4, null),
        ('A', 'g1', 'instrument_text', 'Loan', 7, 10, null),
        ('A', 'g2', 'issuer', 'Acme', 1, 4, null),
        ('A', 'g2', 'instrument_text', 'Loan', 16, 19, null),
        ('A', 'g3', 'issuer', 'Acme', 1, 4, null),
        ('A', 'g3', 'affiliation_marker', 'Non-Affiliated Issuer', 8, 28, '| '),
        ('A', 'g4', 'issuer', 'Acme', 1, 4, null),
        ('A', 'g4', 'instrument_text', 'Other', 8, 12, null),
        ('A', 'g5', 'issuer', 'Acme', 1, 4, null),
        ('A', 'g6', 'issuer', 'Acmx', 1, 4, null)
    ) t(accession, context_id, part, text, part_start, part_end, lead_text)
{% endset %}
with got as (
    {{ label_part_rebuild_problems(lab_sql, parts_sql) }}
)
, expected as (
    select * from (values ('g2'), ('g4'), ('g5'), ('g6')) t(context_id)
)
select coalesce(g.context_id, e.context_id) as context_id, g.problem
from got g full join expected e on e.context_id = g.context_id
where g.context_id is null or e.context_id is null
