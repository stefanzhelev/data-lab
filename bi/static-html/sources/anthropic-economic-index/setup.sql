-- Runs first: the key to the Hugging Face S3 bucket the dbt marts are written to
-- (dbt/models/anthropic-economic-index/, s3://data-lab/anthropic-economic-index/mart/). The placeholders are
-- filled in from the environment or the repo's .env by scripts/sources.mjs.
CREATE SECRET hf_s3 (
    TYPE s3,
    KEY_ID '${HF_S3_ACCESS_KEY}',
    SECRET '${HF_S3_SECRET_ACCESS_KEY}',
    REGION '${HF_S3_REGION}',
    ENDPOINT regexp_replace('${HF_S3_ENDPOINT}', '^https?://', ''),  -- host only
    URL_STYLE 'path',
    SCOPE 's3://data-lab/anthropic-economic-index/'
);
