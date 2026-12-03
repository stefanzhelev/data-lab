-- The plausibility ceilings (fas_calc_metrics.max_plausible) drop a few scaling errors, not a large
-- share of the data: more than 1% dropped means a ceiling is too low or the IMF changed a unit.
select count(*) filter (where is_implausible) as dropped, count(*) as total
from {{ ref('fas_calc_metric_values') }}
having count(*) filter (where is_implausible) > 0.01 * count(*)
