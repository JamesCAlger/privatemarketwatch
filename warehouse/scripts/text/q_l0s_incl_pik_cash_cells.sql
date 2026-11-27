-- Text slice L task L0: positions whose spread_cash cell prints "incl"/"includes" a PIK part (for example "S+#% (incl. #%
-- PIK)"). On these the printed margin is read by a spread_pct / spread_bps rule as the cash margin, but the text says it
-- contains the PIK part, so spread_cash may hold a margin that includes PIK (the PIK number is read as pik_rate). Counted
-- for the owner; no rule is changed by L0. Run after L0 (field spread_cash). Read-only.
select c.cik, count(distinct (c.accession, c.context_id)) as positions
    , count(distinct (c.accession, c.context_id)) filter (where r.pik_rate is not null) as with_pik_rate_read
    , min(c.cell_text) as example
from int_text_rate_read_cell c
join int_text_rate_read r on r.accession = c.accession and r.context_id = c.context_id
where c.field = 'spread_cash' and c.status = 'read' and regexp_matches(lower(c.cell_text), 'incl')
group by 1 order by 1
