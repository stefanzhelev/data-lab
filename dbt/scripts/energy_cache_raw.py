"""Cache Our World in Data's energy dataset, byte for byte, in the Hugging Face S3 raw bucket.

OWID replaces its files in place (the GitHub repo's master branch and the grapher download), so the
cache is keyed by the date it was taken (the snapshot): each file goes to
s3://<bucket>/owid-energy/<snapshot>/<file>, the folder the dbt sources read
(dbt/models/owid-energy/sources/). A snapshot already in the cache is left as it is. The Dagster job
owid_energy_job runs this as its first step.

    uv run --group dbt python dbt/scripts/energy_cache_raw.py                        # snapshot dated today (UTC)
    uv run --group dbt python dbt/scripts/energy_cache_raw.py --snapshot 2026-12-06  # name it yourself
    uv run --group dbt python dbt/scripts/energy_cache_raw.py --dry-run              # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it). Set `energy_snapshot` in dbt_project.yml to build from a new snapshot outside Dagster.
"""

import argparse
import datetime as dt
import os
import ssl
import urllib.request
from pathlib import Path

import boto3
import certifi
from botocore.config import Config
from botocore.exceptions import ClientError

PREFIX = "owid-energy"  # the project's folder in the raw bucket
FILES = {
    # The energy dataset, all countries, regions and columns (https://github.com/owid/energy-data).
    "owid-energy-data.csv": "https://raw.githubusercontent.com/owid/energy-data/master/owid-energy-data.csv",
    # Each country's continent, OWID's region list.
    "continents.csv": "https://ourworldindata.org/grapher/continents-according-to-our-world-in-data.csv"
    "?v=1&csvType=full&useColumnShortNames=true",
}
TLS = ssl.create_default_context(cafile=certifi.where())
HEADERS = {"User-Agent": "data-lab raw cache (python urllib)"}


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

    for name, url in FILES.items():
        key = f"{PREFIX}/{args.snapshot}/{name}"
        try:
            size = s3.head_object(Bucket=bucket, Key=key)["ContentLength"]
            print(f"cached   {size / 1e6:8.1f} MB  s3://{bucket}/{key}")
            continue
        except ClientError as e:
            if e.response["Error"]["Code"] not in ("404", "NoSuchKey", "NotFound"):
                raise
        if args.dry_run:
            print(f"would copy {url}")
            continue
        request = urllib.request.Request(url, headers=HEADERS)  # noqa: S310 (fixed https URL)
        with urllib.request.urlopen(request, timeout=600, context=TLS) as resp:  # noqa: S310 (fixed https URL)
            body = resp.read()
        s3.put_object(Bucket=bucket, Key=key, Body=body)
        print(f"copied   {len(body) / 1e6:8.1f} MB  s3://{bucket}/{key}")


if __name__ == "__main__":
    main()
