-- T10: which funds declare filed_total_excludes_cash (stg_reading_rule). Read-only.
select cik, valid_from, valid_to, count(*) as rules from stg_reading_rule where action = 'filed_total_excludes_cash' group by all order by all
