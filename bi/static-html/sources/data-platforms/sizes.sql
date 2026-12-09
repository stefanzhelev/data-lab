-- One row: what goes in and what comes out at sf1, from the parquet files' own metadata. The raw files are
-- one shared set every platform reads; the curated ones hold the same rows, but their size depends on the engine
-- that writes them (compression, encodings), so it is a range over the platforms.
WITH raw AS (
    SELECT regexp_extract(file_name, 'data-platforms/([^/]+)/', 1) AS platform,
        count(*) AS files, sum(num_rows) AS rows, sum(file_size_bytes) AS bytes
    FROM parquet_file_metadata('s3://data-lab-raw/data-platforms/_tpch/sf1/*.parquet')
    GROUP BY ALL
),
curated AS (
    SELECT regexp_extract(file_name, 'data-platforms/([^/]+)/', 1) AS platform,
        count(*) AS files, sum(num_rows) AS rows, sum(file_size_bytes) AS bytes
    FROM parquet_file_metadata('s3://data-lab-curated/data-platforms/*/tpch/sf1/mart/*.parquet')
    GROUP BY ALL
)
SELECT
    (SELECT max(files) FROM raw) AS raw_files,
    (SELECT max(rows) FROM raw) AS raw_rows,
    (SELECT round(max(bytes) / 1e9, 2) FROM raw) AS raw_gb,
    (SELECT max(files) FROM curated) AS curated_files,
    (SELECT max(rows) FROM curated) AS curated_rows,
    (SELECT round(max(bytes) / 1e9, 4) FROM curated) AS curated_gb,
    (SELECT round(min(bytes) / 1e6, 1) FROM curated) AS curated_mb_min,
    (SELECT round(max(bytes) / 1e6, 1) FROM curated) AS curated_mb_max;
