-- depends_on: {{ source('plat_raw', 'region') }}
select
    r_regionkey as region_key,
    r_name as region
from {{ plat_raw('region') }}
