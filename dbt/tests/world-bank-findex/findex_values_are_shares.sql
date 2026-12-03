-- Every value is a share of adults, from 0 to 1: a value outside means the World Bank changed the
-- unit (to percentages, say), and every chart would be off by 100.
select economy, wave, split, population_group, indicator, value
from {{ ref('findex_calc_values') }}
where value < 0 or value > 1
