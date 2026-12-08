-- depends_on: {{ source('plat_raw', 'customer') }}
select
    c_custkey as customer_key,
    c_name as customer,
    c_nationkey as nation_key,
    c_acctbal as account_balance,
    c_mktsegment as market_segment
from {{ plat_raw('customer') }}
