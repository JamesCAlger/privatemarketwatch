-- T7: the blocks the planned seeded cases name (case block and, for a move, target block), with their key, level, kinds,
-- status, unit and whether the case's member is a position member of the block (in_block) and of the target
-- (in_target). Written before the trial is run, to fill the case file. Read-only. Run from warehouse/.
with plan as (
    select * from (values
          ('t7-01', '0001628280-26-067383', 184, 'c-89', null)
        , ('t7-02', '0001803498-26-000031', 1548, 'c-1058', null)
        , ('t7-03', '0001812554-26-000060', 807, 'c-507', null)
        , ('t7-04', '0001193125-26-449955', 225, 'C_3cba4c60-2328-4042-8ff9-a9ccebdd831b', null)
        , ('t7-05', '0001628280-26-033248', 298, 'c-95', null)
        , ('t7-06', '0001628280-26-067383', 255, 'c-154', null)
        , ('t7-07', '0001803498-26-000048', 316, 'c-107', null)
        , ('t7-08', '0001812554-26-000047', 218, 'c-56', null)
        , ('t7-09', '0001193125-26-341358', 245, 'C_078f125c-b2c6-42f6-8ff0-c3da4e8ecf52', null)
        , ('t7-10', '0001628280-26-056772', 287, 'c-104', null)
        , ('t7-11', '0001628280-26-050307', 168, 'c-71', null)
        , ('t7-12', '0001803498-26-000031', 1548, 'c-1059', null)
        , ('t7-13', '0001812554-26-000047', 872, 'c-520', null)
        , ('t7-14', '0001193125-26-449955', 247, 'C_6a5e8999-ccd7-4528-a85f-a80d33573a7f', null)
        , ('t7-15', '0001628280-26-056772', 270, 'c-99', null)
        , ('t7-16', '0001628280-26-050307', 151, 'c-54', 154)
        , ('t7-17', '0001803498-26-000048', 331, 'c-115', 335)
        , ('t7-18', '0001812554-26-000060', 219, 'c-55', 223)
        , ('t7-19', '0001193125-26-341358', 216, 'C_e3e9fefe-5421-4a79-8e63-6f825ac3788b', 223)
        , ('t7-20', '0001628280-26-033248', 287, 'c-83', 292)
        , ('t7-21', '0001628280-26-050307', 179, 'c-81', null)
    ) v(case_id, accession, block_row, ctx, target_row)
)
select p.case_id, c.cik, p.accession, p.block_row, c.block_key, c.level, array_to_string(list_sort(c.kinds), '+') as kinds
    , c.status, c.member_count, c.printing_unit, c.filing_role
    , exists (select 1 from int_block_member m where m.accession = p.accession and m.row_index = p.block_row
              and m.member_kind = 'position' and m.member_context_id = p.ctx) as in_block
    , p.target_row, t.block_key as target_key, t.level as target_level, t.status as target_status
    , t.printing_unit as target_unit
    , exists (select 1 from int_block_member m where m.accession = p.accession and m.row_index = p.target_row
              and m.member_context_id = p.ctx) as in_target
from plan p
join int_block_check c on c.accession = p.accession and c.row_index = p.block_row
left join int_block_check t on t.accession = p.accession and t.row_index = p.target_row
order by p.case_id
