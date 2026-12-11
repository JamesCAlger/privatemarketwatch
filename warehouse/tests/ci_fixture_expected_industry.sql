-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true). Text slice I task I9: the industry cases of the
-- fixture, one expectation per published position, per industry block, per held row and finding. Returns every expectation that
-- does not hold and every row with no expectation. The cases:
--   an industry heading read as the industry: fund 1 c-31 to c-35 under "Technology", c-36 and c-37 under "Healthcare";
--   a "(continued)" repeat: fund 1 c-38 sits under the printed row "Healthcare (continued)" and reads "Healthcare";
--   a non-industry section: fund 1 c-10, c-12, c-13 under "Cash and cash equivalents", a not_industry entry (kind cash) of the
--     fund's rule: no industry_text; no issuer of theirs sits under an industry, so industry_filled stays empty with its reason;
--   a tied block named the same: "Total Healthcare" (c-46) and "Total Technology" (c-47) tie and their labels name the
--     heading, and their members ffx:HealthcareMember and ffx:TechnologyMember name it too: the 8 positions are graded checked,
--     route member_string (final fix wave 2026-12-08: the independent route before label; route label before, grade unchanged);
--   a tied block that names another industry: fund 3 "Total Software" (c-48, member us-gaap:SoftwareSectorMember) ties over
--     c-2, c-3, c-4, but the fund's rule reads level 0, the brand heading "Zephyr": names_another, three held rows, one finding
--     (its id is compared across two builds by run_fixture_build.py);
--   unmapped industry texts: fund 1 Gamma Holdings 6, Theta Group 4, Healthcare 3 (13); fund 3 Zephyr 3; these are the
--     fixture's ceilings industry_gics_unmapped_max, and the count must equal them here.
-- Agreement on invented rows shows the rules run as stated; it says nothing about any fund's data.
{{ config(enabled=var('ci_fixture', false)) }}
with expected_read as (
    select * from (values
          ('0000000001', 'c-31', 'Technology', 'read', 'Technology', 'printed', null, 'checked', 'member_string', 'mapped')
        , ('0000000001', 'c-32', 'Technology', 'read', 'Technology', 'printed', null, 'checked', 'member_string', 'mapped')
        , ('0000000001', 'c-33', 'Technology', 'read', 'Technology', 'printed', null, 'checked', 'member_string', 'mapped')
        , ('0000000001', 'c-34', 'Technology', 'read', 'Technology', 'printed', null, 'checked', 'member_string', 'mapped')
        , ('0000000001', 'c-35', 'Technology', 'read', 'Technology', 'printed', null, 'checked', 'member_string', 'mapped')
        , ('0000000001', 'c-36', 'Healthcare', 'read', 'Healthcare', 'printed', null, 'checked', 'member_string', 'unmapped')
        , ('0000000001', 'c-37', 'Healthcare', 'read', 'Healthcare', 'printed', null, 'checked', 'member_string', 'unmapped')
        , ('0000000001', 'c-38', 'Healthcare', 'read', 'Healthcare', 'printed', null, 'checked', 'member_string', 'unmapped')
        , ('0000000001', 'c-10', null, 'not_industry', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000001', 'c-12', null, 'not_industry', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000001', 'c-13', null, 'not_industry', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000001', 'c-7', 'Gamma Holdings', 'read', 'Gamma Holdings', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-8', 'Gamma Holdings', 'read', 'Gamma Holdings', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-17', 'Gamma Holdings', 'read', 'Gamma Holdings', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-18', 'Gamma Holdings', 'read', 'Gamma Holdings', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-20', 'Gamma Holdings', 'read', 'Gamma Holdings', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-21', 'Gamma Holdings', 'read', 'Gamma Holdings', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-24', 'Theta Group', 'read', 'Theta Group', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-25', 'Theta Group', 'read', 'Theta Group', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-27', 'Theta Group', 'read', 'Theta Group', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-91', 'Theta Group', 'read', 'Theta Group', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000001', 'c-3', null, 'no_heading_at_level', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000001', 'c-4', null, 'no_heading_at_level', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000001', 'c-40', null, 'no_heading_at_level', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000001', 'c-41', null, 'no_heading_at_level', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000001', 'c-42', null, 'no_heading_at_level', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000002', 'c-2', null, 'no_rule', null, null, 'no_issuer_under_an_industry', 'untested', null, 'no_industry')
        , ('0000000003', 'c-2', 'Zephyr', 'read', 'Zephyr', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000003', 'c-3', 'Zephyr', 'read', 'Zephyr', 'printed', null, 'untested', null, 'unmapped')
        , ('0000000003', 'c-4', 'Zephyr', 'read', 'Zephyr', 'printed', null, 'untested', null, 'unmapped')
    ) t(cik, context_id, industry_text, status, industry_filled, industry_fill_source, fill_empty_reason, grade, checked_by
        , gics_status)
)

, actual_read as (
    select r.cik, r.context_id, r.industry_text, r.status, r.industry_filled, r.industry_fill_source, r.fill_empty_reason
        , r.grade, r.checked_by, g.gics_status
    from {{ ref('int_industry_read') }} r
    left join {{ ref('int_industry_gics') }} g on g.accession = r.accession and g.context_id = r.context_id
)

, expected_block as (
    select * from (values
          ('0000000001', 'c-46', 'ties', 'named_same', 'member_string', 'Healthcare', 3)
        , ('0000000001', 'c-47', 'ties', 'named_same', 'member_string', 'Technology', 5)
        , ('0000000003', 'c-48', 'ties', 'names_another', null, 'Zephyr', 3)
    ) t(cik, context_id, block_status, check_status, named_by, industry_text, positions_published)
)

, actual_block as (
    select cik, context_id, block_status, check_status, named_by, industry_text, positions_published
    from {{ ref('int_industry_block') }}
)

, held as (
    select cik, context_id, constraint_name from {{ ref('int_industry_held') }}
)

, unmapped as (
    select r.cik, count(*) as positions
    from {{ ref('int_industry_read') }} r
    join {{ ref('int_industry_gics') }} g on g.accession = r.accession and g.context_id = r.context_id
    where g.gics_status = 'unmapped'
    group by r.cik
)

select coalesce(e.cik, a.cik) as cik, coalesce(e.context_id, a.context_id) as context_id, 'read differs or missing' as problem
from expected_read e
full join actual_read a on a.cik = e.cik and a.context_id = e.context_id
where e.cik is null or a.cik is null
   or a.industry_text is distinct from e.industry_text or a.status is distinct from e.status
   or a.industry_filled is distinct from e.industry_filled or a.industry_fill_source is distinct from e.industry_fill_source
   or a.fill_empty_reason is distinct from e.fill_empty_reason or a.grade is distinct from e.grade
   or a.checked_by is distinct from e.checked_by or a.gics_status is distinct from e.gics_status
union all
-- the "(continued)" case: c-38's heading row is the printed repeat, not the first "Healthcare" row
select '0000000001', 'c-38', 'c-38 does not sit under the printed row "Healthcare (continued)"'
where not exists (
    select 1 from {{ ref('int_position_heading') }}
    where accession = '0000000001-26-000011' and context_id = 'c-38' and heading_level = 0
      and text = 'Healthcare (continued)' and is_continued)
union all
-- the non-industry case: the three cash positions read the not_industry entry of kind cash
select '0000000001', '-', 'the three cash positions do not read a not_industry entry of kind cash'
where (select count(*) from {{ ref('int_industry_read') }}
       where cik = '0000000001' and context_id in ('c-10', 'c-12', 'c-13') and not_industry_kind = 'cash') <> 3
union all
select coalesce(e.cik, a.cik), coalesce(e.context_id, a.context_id), 'industry block differs or missing'
from expected_block e
full join actual_block a on a.cik = e.cik and a.context_id = e.context_id
where e.cik is null or a.cik is null
   or a.block_status is distinct from e.block_status or a.check_status is distinct from e.check_status
   or a.named_by is distinct from e.named_by or a.industry_text is distinct from e.industry_text
   or a.positions_published <> e.positions_published
union all
-- held rows: exactly fund 3's c-2, c-3, c-4 under tied_block_names_another_industry
select coalesce(h.cik, '(none)'), coalesce(h.context_id, '-'), 'held rows are not fund 3 c-2, c-3, c-4 (names another industry)'
from (select * from held union all select null, null, null where not exists (select 1 from held)) h
where h.cik is distinct from '0000000003' or h.context_id not in ('c-2', 'c-3', 'c-4')
   or h.constraint_name is distinct from 'tied_block_names_another_industry'
   or (select count(*) from held) <> 3
union all
-- one finding, three positions
select '0000000003', '-', 'not exactly one industry finding (fund 3, names another industry, 3 positions)'
where (select count(*) from {{ ref('int_industry_finding') }}) <> 1
   or not exists (select 1 from {{ ref('int_industry_finding') }}
                  where cik = '0000000003' and constraint_name = 'tied_block_names_another_industry' and positions = 3)
union all
-- unmapped texts: the count equals the fixture ceiling (fund 1 13, fund 3 3), not only stays under it
select coalesce(u.cik, x.cik), '-', 'unmapped positions differ from the fixture ceiling'
from unmapped u
full join (values ('0000000001', 13), ('0000000003', 3)) x(cik, positions) on x.cik = u.cik
where u.cik is null or x.cik is null or u.positions <> x.positions
