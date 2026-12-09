-- Table: does every platform give the same answer? Each mart's rows, read back from the curated bucket (the
-- latest run per platform and scale), as one fingerprint per mart: the xor of every row's hash, with types
-- made alike (Snowflake's numbers are decimals, ClickHouse's counts unsigned) and averages rounded to 5 places:
-- Snowflake keeps an average of decimals to 6 places (16.2671875 is 16.267188 there, 16.267187 as DuckDB's
-- double rounds), and engines add floating point numbers in different orders. A platform matches when all four
-- fingerprints and row counts equal DuckDB's.
WITH marts AS (
    SELECT 'pricing_summary' AS mart, regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']) AS k,
        count(*) AS row_count,
        bit_xor(hash(return_flag, line_status, sum_quantity::DECIMAL(18, 2), sum_extended_price::DECIMAL(18, 2),
            sum_revenue::DECIMAL(18, 2), sum_charge::DECIMAL(18, 2), round(avg_quantity, 5), round(avg_price, 5),
            round(avg_discount, 5), line_count::BIGINT)) AS fingerprint
    FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/pricing_summary.parquet', filename = true, union_by_name = true)
    GROUP BY ALL
    UNION ALL
    SELECT 'revenue_by_nation_month', regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']),
        count(*),
        bit_xor(hash(region, nation, month, sum_revenue::DECIMAL(18, 2), order_count::BIGINT, line_count::BIGINT))
    FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/revenue_by_nation_month.parquet', filename = true, union_by_name = true)
    GROUP BY ALL
    UNION ALL
    SELECT 'customer_value', regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']),
        count(*),
        bit_xor(hash(customer_key::BIGINT, market_segment, nation, order_count::BIGINT, sum_revenue::DECIMAL(18, 2),
            first_order_date, last_order_date))
    FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/customer_value.parquet', filename = true, union_by_name = true)
    GROUP BY ALL
    UNION ALL
    SELECT 'supplier_delivery', regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']),
        count(*),
        bit_xor(hash(supplier_key::BIGINT, supplier, supplier_nation, line_count::BIGINT, late_line_count::BIGINT,
            round(avg_transit_days, 5)))
    FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/supplier_delivery.parquet', filename = true, union_by_name = true)
    GROUP BY ALL
),
m AS (
    SELECT mart, k.p AS platform_key, k.s::DOUBLE AS scale, row_count, fingerprint FROM marts
)
SELECT
    CASE m.platform_key
        WHEN 'duckdb' THEN 'DuckDB' WHEN 'ducklake' THEN 'DuckLake' WHEN 'clickhouse' THEN 'ClickHouse'
        WHEN 'snowflake' THEN 'Snowflake' WHEN 'ducklake_iceberg' THEN 'DuckLake + Iceberg'
        WHEN 'ducklake_local' THEN 'DuckLake, local catalog'
    END AS platform,
    m.scale,
    count(*) AS marts,
    count(*) FILTER (m.fingerprint = d.fingerprint AND m.row_count = d.row_count) AS marts_matching,
    sum(m.row_count) AS mart_rows
FROM m JOIN m AS d ON d.platform_key = 'duckdb' AND d.mart = m.mart AND d.scale = m.scale
WHERE m.scale >= 1
GROUP BY ALL
ORDER BY m.scale, platform;
