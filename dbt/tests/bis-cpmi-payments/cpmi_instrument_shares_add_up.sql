{{ config(severity='warn') }}
-- The shares of the number of cashless payments made with credit transfers, direct debits, cheques,
-- cards and e-money, and other instruments add up to 100, give or take a point. A warning, not an
-- error: the BIS's own tables don't always (France in 2020: 109, cards 66% against 59% the years either
-- side), and the page draws them as published.
select country, year, sum(number_share_pct) as total
from {{ ref('cpmi_mart_instruments') }}
where level = 'instrument'
group by all
having abs(sum(number_share_pct) - 100) > 1
