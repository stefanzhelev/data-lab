-- depends_on: {{ source('plat_raw', 'lineitem') }}
select
    l_orderkey as order_key,
    l_linenumber as line_number,
    l_suppkey as supplier_key,
    l_quantity as quantity,
    l_extendedprice as extended_price,
    l_discount as discount,
    l_tax as tax,
    l_returnflag as return_flag,
    l_linestatus as line_status,
    l_shipdate as ship_date,
    l_commitdate as commit_date,
    l_receiptdate as receipt_date,
    l_shipmode as ship_mode
    {{- plat_partition_column('ship_month', 'l_shipdate') }}
from {{ plat_raw('lineitem') }}
{{ plat_period_filter('l_shipdate') }}
