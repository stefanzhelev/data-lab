"""Cache Epoch AI's "AI data centers" download, byte for byte, in the Hugging Face S3 raw bucket.

Epoch AI publishes the dataset as files that are replaced in place, with no versions, so the cache is
keyed by the date it was taken (the snapshot): the ZIP of all datasets goes to
s3://<bucket>/epoch-ai-data-centers/<snapshot>/data_centers.zip and each file in it to
s3://<bucket>/epoch-ai-data-centers/<snapshot>/data_centers/<file>, the folder the dbt sources read
(dbt/models/epoch-ai-data-centers/sources/). A snapshot already in the cache is left as it is.

    uv run --group dbt python dbt/scripts/aidc_cache_raw.py                        # snapshot dated today (UTC)
    uv run --group dbt python dbt/scripts/aidc_cache_raw.py --snapshot 2026-12-02  # name it yourself
    uv run --group dbt python dbt/scripts/aidc_cache_raw.py --dry-run              # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it).
Then set `aidc_snapshot` in dbt_project.yml to the new snapshot: it is also the date the models
treat as today, splitting observed capacity from planned.
"""

import argparse
import datetime as dt
import io
import os
import urllib.request
import zipfile
from pathlib import Path

import boto3
from botocore.config import Config

URL = "https://epoch.ai/data/data_centers/data_centers.zip"  # "All datasets" on epoch.ai/data/ai-data-centers
PREFIX = "epoch-ai-data-centers"  # the project's folder in the raw bucket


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
    parser.add_argument("--snapshot", default=dt.datetime.now(dt.UTC).date().isoformat(), help="YYYY-MM-DD")
    parser.add_argument("--dry-run", action="store_true", help="list the copies without making them")
    args = parser.parse_args()
    dt.date.fromisoformat(args.snapshot)  # fail early on a malformed date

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

    root = f"{PREFIX}/{args.snapshot}"
    cached = s3.list_objects_v2(Bucket=bucket, Prefix=f"{root}/").get("Contents", [])
    if cached:
        for obj in cached:
            print(f"cached   {obj['Size'] / 1e3:8.1f} kB  s3://{bucket}/{obj['Key']}")
        print(f"snapshot {args.snapshot} is already cached; pick another --snapshot to take a new one")
        return

    with urllib.request.urlopen(URL) as resp:  # noqa: S310 (fixed https URL)
        data = resp.read()
    with zipfile.ZipFile(io.BytesIO(data)) as zf:
        members = [(f"{root}/data_centers/{m.filename}", zf.read(m)) for m in zf.infolist() if not m.is_dir()]
    files = [(f"{root}/data_centers.zip", data), *members]

    for key, body in files:
        if args.dry_run:
            print(f"would copy {len(body) / 1e3:8.1f} kB  s3://{bucket}/{key}")
            continue
        s3.put_object(Bucket=bucket, Key=key, Body=body)
        print(f"copied   {len(body) / 1e3:8.1f} kB  s3://{bucket}/{key}")


if __name__ == "__main__":
    main()
