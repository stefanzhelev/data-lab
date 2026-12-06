"""Cache the Anthropic Economic Index source files, byte for byte, in the Hugging Face S3 raw bucket.

Copies each file from the Hugging Face dataset at a pinned commit to
s3://<bucket>/anthropic-economic-index/<commit>/<path in the dataset>, the folder the dbt
sources read (dbt/models/anthropic-economic-index/sources/). A file already in the cache is skipped:
a commit's files never change.

The Dagster job anthropic_economic_index_job runs this as its first step.

    uv run --group dbt python dbt/scripts/aei_cache_raw.py            # cache the pinned commit
    uv run --group dbt python dbt/scripts/aei_cache_raw.py --dry-run  # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it).
The commit is `aei_commit` in dbt/dbt_project.yml, the one the dbt sources read: to move to a new
dataset commit, change it there (and FILES here if the new commit adds or moves files).
"""

import argparse
import os
import urllib.request
from pathlib import Path

import boto3
import yaml
from botocore.config import Config
from botocore.exceptions import ClientError

DATASET = "Anthropic/EconomicIndex"
DBT_PROJECT = Path(__file__).resolve().parents[1] / "dbt_project.yml"
COMMIT = yaml.safe_load(DBT_PROJECT.read_text())["vars"]["aei_commit"]
PREFIX = "anthropic-economic-index"  # the project's folder in the raw bucket

# Usage data for the releases since geography was added (2025-09-15), both sources, plus each
# release's documentation. The two 2025 releases before that hold task-share tables of another
# shape; release_2025_09_15's aei_enriched_* file repeats its aei_raw_* rows, so it is left out.
FILES = [
    "release_2025_09_15/data/intermediate/aei_raw_claude_ai_2025-08-04_to_2025-08-11.csv",
    "release_2025_09_15/data/intermediate/aei_raw_1p_api_2025-08-04_to_2025-08-11.csv",
    "release_2025_09_15/data_documentation.md",
    "release_2025_09_15/data/intermediate/iso_country_codes.csv",  # ISO2 -> ISO3: older releases use ISO2
    "release_2026_01_15/data/intermediate/aei_raw_claude_ai_2025-11-13_to_2025-11-20.csv",
    "release_2026_01_15/data/intermediate/aei_raw_1p_api_2025-11-13_to_2025-11-20.csv",
    "release_2026_01_15/data_documentation.md",
    "release_2026_03_24/data/aei_raw_claude_ai_2026-02-05_to_2026-02-12.csv",
    "release_2026_03_24/data/aei_raw_1p_api_2026-02-05_to_2026-02-12.csv",
    "release_2026_03_24/data_documentation.md",
    "release_2026_06_26/data/aei_claude_ai_2026-06-26.csv",
    "release_2026_06_26/data/aei_1p_api_2026-06-26.csv",
    "release_2026_06_26/data_documentation.md",
]


def load_dotenv() -> None:
    env = Path(__file__).resolve().parents[2] / ".env"
    if not env.exists():
        return
    for line in env.read_text().splitlines():
        key, sep, value = line.partition("=")
        if sep and not key.strip().startswith("#"):
            os.environ.setdefault(key.strip(), value.strip().strip("'\""))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="list the copies without making them")
    args = parser.parse_args()

    load_dotenv()
    bucket = os.environ.get("DATALAB_S3_RAW_BUCKET", "data-lab-raw")
    s3 = boto3.client(
        "s3",
        endpoint_url=os.environ["DATALAB_S3_ENDPOINT"],
        region_name=os.environ["DATALAB_S3_REGION"],
        aws_access_key_id=os.environ["DATALAB_S3_ACCESS_KEY"],
        aws_secret_access_key=os.environ["DATALAB_S3_SECRET_ACCESS_KEY"],
        # The HF S3 API wants path-style URLs and rejects newer boto3 checksum defaults.
        config=Config(
            s3={"addressing_style": "path"},
            request_checksum_calculation="when_required",
            response_checksum_validation="when_required",
        ),
    )

    for path in FILES:
        key = f"{PREFIX}/{COMMIT}/{path}"
        try:
            size = s3.head_object(Bucket=bucket, Key=key)["ContentLength"]
            print(f"cached   {size / 1e6:8.1f} MB  s3://{bucket}/{key}")
            continue
        except ClientError as e:
            if e.response["Error"]["Code"] not in ("404", "NoSuchKey", "NotFound"):
                raise
        url = f"https://huggingface.co/datasets/{DATASET}/resolve/{COMMIT}/{path}"
        if args.dry_run:
            print(f"would copy {url}")
            continue
        with urllib.request.urlopen(url) as resp:  # noqa: S310 (fixed https URL)
            s3.upload_fileobj(resp, bucket, key)
        size = s3.head_object(Bucket=bucket, Key=key)["ContentLength"]
        print(f"copied   {size / 1e6:8.1f} MB  s3://{bucket}/{key}")


if __name__ == "__main__":
    main()
