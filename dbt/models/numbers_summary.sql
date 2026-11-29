select
    count(*) as row_count,
    sum(n) as total,
    count(*) filter (where is_even) as even_count
from {{ ref('numbers') }}
