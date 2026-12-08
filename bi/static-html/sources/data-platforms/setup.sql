-- Runs first: the key to the Hugging Face S3 bucket data-lab-curated, where each benchmark run writes its
-- record and its usage summary (s3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/runs/, see
-- dagster/data_lab_dagster/platforms.py and data-platforms/run.sh). The placeholders are filled in from
-- the environment or the repo's .env by scripts/sources.mjs.
CREATE SECRET hf_s3 (
    TYPE s3,
    KEY_ID '${DATALAB_S3_ACCESS_KEY}',
    SECRET '${DATALAB_S3_SECRET_ACCESS_KEY}',
    REGION '${DATALAB_S3_REGION}',
    ENDPOINT regexp_replace('${DATALAB_S3_ENDPOINT}', '^https?://', ''),  -- host only
    URL_STYLE 'path',
    SCOPE 's3://data-lab-curated/data-platforms/'
);

-- The raw files too (sizes.sql): the same key, scoped to the benchmark's raw folder.
CREATE SECRET hf_s3_raw (
    TYPE s3,
    KEY_ID '${DATALAB_S3_ACCESS_KEY}',
    SECRET '${DATALAB_S3_SECRET_ACCESS_KEY}',
    REGION '${DATALAB_S3_REGION}',
    ENDPOINT regexp_replace('${DATALAB_S3_ENDPOINT}', '^https?://', ''),  -- host only
    URL_STYLE 'path',
    SCOPE 's3://data-lab-raw/data-platforms/'
);
