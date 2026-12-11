-- Slice I final fix wave (F1, 2026-12-08): the blocks whose label and member name different things (label_member_differ true):
-- for the owner, a question, not a finding.
select cik, report_date, accession, block_id, check_status, named_by, printed_label, member, industry_text, label_names_industry
    , member_names_industry, positions_published
from int_industry_block
where label_member_differ
order by cik, report_date, block_id
