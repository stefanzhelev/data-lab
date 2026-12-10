-- depends_on: {{ source('plat_raw', 'orders') }}
select
    o_orderkey as order_key,
    o_custkey as customer_key,
    o_orderstatus as order_status,
    o_totalprice as total_price,
    o_orderdate as order_date,
    o_orderpriority as order_priority
    {{- plat_partition_column('order_month', 'o_orderdate') }}
from {{ plat_raw('orders') }}
{{ plat_period_filter('o_orderdate') }}
