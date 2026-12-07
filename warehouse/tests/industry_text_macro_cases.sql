-- Text slice I task I1: cases for macros industry_text and the member string test (industry_member_name_key against
-- industry_heading_name_key), on invented texts. Returns each case whose result is not the expected one; ceiling 0, error.
-- industry_text: " (continued)" in any case and the typo "(continued0" removed, trailing footnote marks removed, white space
-- runs made one space, case kept. FALSE POSITIVES: a bracketed word that is not a digit mark stays ("Airlines (Passenger
-- Airlines)", "(REITs)"); a 'continued' that does not end the text stays.
-- Member test: equal by string when '&' stands for 'And', a trailing 'Sector' and the prefix are dropped. FALSE POSITIVES: a
-- generic sector member over a longer word (Healthcare over "Health Care Services"), singular against plural
-- (ContainerAndPackaging over "Containers & Packaging") and another industry are not equal.
with text_cases as (
    select * from (values
        ('Software (continued)', 'Software'),
        ('Software (Continued)', 'Software'),
        ('Software (continued0', 'Software'),
        ('Software  (2)', 'Software'),
        ('Software (continued) (12)', 'Software'),
        ('Health  Care   Services', 'Health Care Services'),
        ('Airlines (Passenger Airlines)', 'Airlines (Passenger Airlines)'),
        ('Equity Real Estate Investment Trusts (REITs)', 'Equity Real Estate Investment Trusts (REITs)'),
        ('Continued Care Services', 'Continued Care Services')
    ) t(printed, expected)
)

, member_cases as (
    select * from (values
        ('x:AirFreightLogisticsSectorMember', 'Air Freight & Logistics', true),
        ('x:CommercialAndProfessionalServicesMember', 'Commercial & Professional Services (continued)', true),
        ('us-gaap:FinancialServicesSectorMember', 'Financial Services', true),
        ('us-gaap:HealthcareSectorMember', 'Health Care Services', false),
        ('us-gaap:ContainerAndPackagingSectorMember', 'Containers & Packaging', false),
        ('x:AirlinesSectorMember', 'Auto Components', false)
    ) t(member, heading, expected)
)

select 'industry_text' as macro, printed as input, expected, {{ industry_text('printed') }} as result
from text_cases
where {{ industry_text('printed') }} is distinct from expected
union all
select 'member_name_key', member || ' / ' || heading, cast(expected as varchar)
    , cast({{ industry_member_name_key('member') }} = {{ industry_heading_name_key('heading') }} as varchar)
from member_cases
where ({{ industry_member_name_key('member') }} = {{ industry_heading_name_key('heading') }}) is distinct from expected
