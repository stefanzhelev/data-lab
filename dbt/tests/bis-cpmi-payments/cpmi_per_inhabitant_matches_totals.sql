-- The published ratios agree with the totals they come from, to 1%: cashless payments per inhabitant
-- with their number over the population, and GDP per capita with GDP over the population. A mismatch
-- means a unit multiplier ("6: Millions") was read wrong (cpmi_calc_values), and every total is off by
-- a power of ten.
select country, year, 'cashless payments per inhabitant' as measure,
       cashless_per_inhabitant as published, cashless_payments / population as computed
from {{ ref('cpmi_mart_countries') }}
where abs(cashless_payments / population / cashless_per_inhabitant - 1) > 0.01
union all
select country, year, 'GDP per capita',
       gdp_per_capita_usd, gdp_usd / population
from {{ ref('cpmi_mart_countries') }}
where abs(gdp_usd / population / gdp_per_capita_usd - 1) > 0.01
