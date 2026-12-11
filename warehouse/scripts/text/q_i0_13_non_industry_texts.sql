-- Slice I task I0 (b): heading texts at the fund's industry level (Apollo 1, the others 0) that are not industries, by a
-- word pattern on the cleaned, case-folded text (cleaning as q_i0_11): commitments ('commitment'), joint_venture ('joint
-- venture'), structured_finance ('structured finance'), cash ('cash'). Also listed as borderline: texts that name a kind
-- of financing or vehicle rather than a business ('asset backed', 'special purpose', 'fund finance', 'investment fund',
-- 'financing'); production holds most of these as its industry. Per text: positions, first and last quarter, quarters,
-- positions with a production row, of those with a production industry, and equal to it.
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, prod as (
    select accession_number as accession, src_context_id as context_id, trim(extracted_industry) as ind from stg_holdings
)
, h as (
    select p.cik, p.report_date, p.accession, p.context_id
        , trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g')) as clean
    from int_position_heading h join pos p using (accession, context_id)
    where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
)
, k as (
    select h.*, lower(clean) as t,
        case
            when lower(clean) like '%commitment%' then 'commitments'
            when lower(clean) like '%joint venture%' then 'joint_venture'
            when lower(clean) like '%structured finance%' then 'structured_finance'
            when lower(clean) like '%cash%' then 'cash'
            when regexp_matches(lower(clean), 'asset backed|asset based|special purpose|fund finance|investment fund|^financing$') then 'borderline'
        end as kind
    from h
)
select k.cik, k.kind, mode(k.clean) as text_as_printed, count(*) as positions, min(k.report_date) as first_quarter,
    max(k.report_date) as last_quarter, count(distinct k.report_date) as quarters,
    count(pr.context_id) as with_prod_row, count(pr.ind) filter (where pr.ind <> '') as prod_has_industry,
    count(*) filter (where lower(pr.ind) = k.t) as eq_prod
from k left join prod pr using (accession, context_id)
where k.kind is not null
group by k.cik, k.kind, k.t order by 1, 2, 4 desc
