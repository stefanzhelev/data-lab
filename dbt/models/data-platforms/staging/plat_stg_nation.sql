-- depends_on: {{ source('plat_raw', 'nation') }}
select
    n_nationkey as nation_key,
    n_name as nation,
    n_regionkey as region_key
from {{ plat_raw('nation') }}
