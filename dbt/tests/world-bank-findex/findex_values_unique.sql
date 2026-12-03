-- One value per economy, survey round, population group and indicator: two would mean an economy
-- was surveyed in both 2021 and 2022 (the same round, findex_calc_values).
select economy, wave, split, population_group, indicator, count(*) as n
from {{ ref('findex_calc_values') }}
group by all
having count(*) > 1
