{{ config(severity='warn') }}
-- The shares of the number of cashless payments made with credit transfers, direct debits, cheques,
-- cards and e-money, and other instruments add up to 100, give or take a point. Where the BIS's total
-- is below its instruments' sum (France 2020: 109, cards 66% against 59% the years either side),
-- cpmi_calc_values corrects it and the shares with it (cpmi_corrections_known). A warning, not an
-- error: shares below 100 can mean an instrument a country doesn't publish, not a wrong total.
select country, year, sum(number_share_pct) as total
from {{ ref('cpmi_mart_instruments') }}
where level = 'instrument'
group by all
having abs(sum(number_share_pct) - 100) > 1
