-- Slice 6 S4 design, part C: a check of the "nothing printed" claim. For published drawn loans with no all-in rate
-- whose row prints nothing in the ruled rate columns (groups C3a of q_s4_c_rate_groups.sql, and cik 0001838126 C2a for the
-- all-in column), look at the row above and the row below in the same table (int_page_cell_column, every non-empty
-- cell below the header): does either print text in a ruled rate column, and is that row a position row of its own?
-- A neighbour that is not a position row and prints rate text suggests the terms sit on a wrapped line the page layer
-- does not attach to the position. Per fund. Read-only.
with o as (
    select o.accession, o.context_id, o.cik, o.spread
    from main.int_observation o
    join main.int_observation_field f
        on f.accession = o.accession and f.context_id = o.context_id and f.field = 'interest_rate'
    where f.status_class = 'absent' and o.asset_category = 'LOAN' and o.fair_value > 0 and coalesce(o.cost, 0) >= 0
), rc as (
    select distinct cik, table_signature, header_signature, column_holds from main.int_text_rate_rule where action = 'rate_column'
), pp as (
    select accession, context_id, table_index, row_index, row_in_table from main.int_page_position where placement_status = 'one_row'
), ruled_cell as (
    select cc.accession, cc.table_index, cc.row_in_table, rc.column_holds, cc.text
    from main.int_page_cell_column cc
    join main.int_page_schedule s on s.accession = cc.accession and s.table_index = cc.table_index
    join main.int_page_table t on t.accession = cc.accession and t.table_index = cc.table_index
    join rc on rc.cik = t.cik and rc.table_signature = s.table_signature and rc.header_signature = cc.header_signature
    where cc.column_rule in ('zone', 'prefix_of_next') and regexp_matches(cc.text, '[0-9A-Za-z]')
      and not regexp_full_match(trim(cc.text), '(?i)n\s*/?\s*a\.?')
), own as (
    select p.accession, p.context_id
         , count(rc2.text) as own_cells
         , count(rc2.text) filter (where rc2.column_holds = 'all_in_rate') as own_allin_cells
    from pp p left join ruled_cell rc2
        on rc2.accession = p.accession and rc2.table_index = p.table_index and rc2.row_in_table = p.row_in_table
    group by all
), posrow as (
    select distinct accession, table_index, row_in_table from pp
), nb as (
    select p.accession, p.context_id
         , count(c.text) filter (where pr.accession is null) as nb_cells_not_position
         , count(c.text) filter (where pr.accession is not null) as nb_cells_position
    from pp p
    join ruled_cell c on c.accession = p.accession and c.table_index = p.table_index
        and c.row_in_table in (p.row_in_table - 1, p.row_in_table + 1)
    left join posrow pr on pr.accession = c.accession and pr.table_index = c.table_index and pr.row_in_table = c.row_in_table
    group by all
)
select o.cik
     , case when ow.own_cells = 0 then 'row prints nothing in rate columns'
            when ow.own_allin_cells = 0 and o.spread is not null then 'row prints no all-in, spread given'
            else 'row prints rate text' end as own_row
     , count(*) as positions
     , count(*) filter (where coalesce(n.nb_cells_not_position, 0) > 0) as neighbour_non_position_prints_rate
     , count(*) filter (where coalesce(n.nb_cells_position, 0) > 0) as neighbour_position_prints_rate
from o
join own ow using (accession, context_id)
left join nb n using (accession, context_id)
where ow.own_cells = 0 or (ow.own_allin_cells = 0 and o.spread is not null and o.cik = '0001838126')
group by all
order by 1, 2
