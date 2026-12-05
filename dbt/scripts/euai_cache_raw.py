"""Cache the Eurostat AI adoption datasets, byte for byte, in the Hugging Face S3 raw bucket.

Eurostat replaces its datasets in place, with no versions, so the cache is keyed by the date it was
taken (the snapshot), as for Epoch AI's data. Each dataset goes to
s3://<bucket>/eurostat-ai-adoption/<snapshot>/<dataset>.csv.gz as the API serves it (gzipped
SDMX-CSV), and the code lists that label their dimensions to .../<snapshot>/codelists/<LIST>.tsv:
the folder the dbt sources read (dbt/models/eurostat-ai-adoption/sources/). A snapshot already in the
cache is left as it is. The Dagster job eurostat_ai_adoption_job runs this as its first step.

    uv run --group dbt python dbt/scripts/euai_cache_raw.py                        # snapshot dated today (UTC)
    uv run --group dbt python dbt/scripts/euai_cache_raw.py --snapshot 2026-12-02  # name it yourself
    uv run --group dbt python dbt/scripts/euai_cache_raw.py --dry-run              # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it). Set `euai_snapshot` in dbt_project.yml to build from a new snapshot outside Dagster.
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

PREFIX = "eurostat-ai-adoption"  # the project's folder in the raw bucket
API = "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1"

# Enterprises using AI (by size class; by NACE sector) and individuals using generative AI tools.
DATASETS = ["isoc_eb_ai", "isoc_eb_ain2", "isoc_ai_iaiu"]
# The labels of their dimensions (English).
CODELISTS = ["GEO", "INDIC_IS", "SIZE_EMP", "NACE_R2", "IND_TYPE", "UNIT"]

# certifi's CA bundle: ec.europa.eu's chain ends in GlobalSign Root R46, which the trust store of
# uv's standalone Python doesn't have.
TLS = ssl.create_default_context(cafile=certifi.where())


def files(snapshot: str) -> list[tuple[str, str]]:
    """(S3 key, URL) of every file in a snapshot."""
    root = f"{PREFIX}/{snapshot}"
    data = [(f"{root}/{d}.csv.gz", f"{API}/data/{d}/?format=SDMX-CSV&compressed=true") for d in DATASETS]
    lists = [(f"{root}/codelists/{c}.tsv", f"{API}/codelist/ESTAT/{c}/latest?format=TSV&lang=en") for c in CODELISTS]
    return data + lists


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

    wanted = files(args.snapshot)
    root = f"{PREFIX}/{args.snapshot}/"
    cached = {o["Key"]: o["Size"] for o in s3.list_objects_v2(Bucket=bucket, Prefix=root).get("Contents", [])}
    if all(key in cached for key, _ in wanted):
        for key, _ in wanted:
            print(f"cached   {cached[key] / 1e3:9.1f} kB  s3://{bucket}/{key}")
        print(f"snapshot {args.snapshot} is already cached; pick another --snapshot to take a new one")
        return

    for key, url in wanted:
        if args.dry_run:
            print(f"would copy {url}  ->  s3://{bucket}/{key}")
            continue
        # The uncompressed API stream can stall for minutes; the gzipped one takes seconds.
        with urllib.request.urlopen(url, timeout=300, context=TLS) as resp:  # noqa: S310 (fixed https URL)
            body = resp.read()
        s3.put_object(Bucket=bucket, Key=key, Body=body)
        print(f"copied   {len(body) / 1e3:9.1f} kB  s3://{bucket}/{key}")


if __name__ == "__main__":
    main()
