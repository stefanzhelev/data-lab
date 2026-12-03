-- Counts, rates and shares of GDP are never negative.
select country, year, metric, value
from {{ ref('fas_mart_metrics') }}
where value < 0
