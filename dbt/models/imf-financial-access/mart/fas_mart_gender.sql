-- One row per country, year and product at commercial banks (deposit accounts, depositors, loan
-- accounts, borrowers) where FAS has both sexes: households' accounts or account holders per 1,000
-- adult women and per 1,000 adult men, and the ratio of the two (1 = parity, below 1 = women have
-- fewer per head). Only about 65 countries report by sex.
with v as (
    select
        v.country,
        v.year,
        regexp_replace(v.metric, '_(female|male)_per_1k$', '') as product,
        v.metric like '%\_female\_%' escape '\' as is_female,
        v.value
    from {{ ref('fas_calc_metric_values') }} as v
    join {{ ref('fas_calc_metrics') }} as m using (metric)
    where m.section = 'gender' and not v.is_implausible
)
select
    v.country,
    c.country_name,
    v.year,
    v.product,
    case v.product
        when 'deposit_accounts' then 'Deposit accounts'
        when 'depositors' then 'Depositors'
        when 'loan_accounts' then 'Loan accounts'
        when 'borrowers' then 'Borrowers'
    end as product_label,
    max(v.value) filter (where v.is_female) as female_per_1k,
    max(v.value) filter (where not v.is_female) as male_per_1k,
    max(v.value) filter (where v.is_female) / nullif(max(v.value) filter (where not v.is_female), 0) as female_to_male
from v
join {{ ref('fas_calc_countries') }} as c using (country)
group by all
having female_per_1k is not null and male_per_1k is not null
