"""Cache the IMF Financial Access Survey (FAS) and the code lists that label it in the Hugging Face S3 raw bucket.

The IMF replaces the dataset in place (the dataflow IMF.STA:FAS, data.imf.org/en/datasets/IMF.STA:FAS),
so the cache is keyed by the date it was taken (the snapshot), as for Epoch AI's and Eurostat's data:

- s3://<bucket>/imf-financial-access/<snapshot>/fas.csv.gz: every series, as the SDMX 2.1 API
  serves it ("csvfile", one row per country, series and year), gzipped here: the API sends ~120 MB
  of plain CSV, much of it the same metadata on every row, which gzips to ~4 MB.
- .../<snapshot>/codelists/<CL_ID>.json: the SDMX-JSON code lists of its dimensions (countries,
  indicators, sectors, sex, transformations), as served.

That is the folder the dbt sources read (dbt/models/imf-financial-access/sources/). A snapshot already
in the cache is left as it is.

    uv run --group dbt python dbt/scripts/fas_cache_raw.py                        # snapshot dated today (UTC)
    uv run --group dbt python dbt/scripts/fas_cache_raw.py --snapshot 2026-12-03  # name it yourself
    uv run --group dbt python dbt/scripts/fas_cache_raw.py --dry-run              # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it). Then set `fas_snapshot` in dbt_project.yml to the new snapshot.
"""

import argparse
import datetime as dt
import gzip
import os
import ssl
import urllib.request
from pathlib import Path

import boto3
import certifi
from botocore.config import Config

PREFIX = "imf-financial-access"  # the project's folder in the raw bucket
API = "https://api.imf.org/external/sdmx"

# All of FAS as CSV: the 2.1 "csvfile" format has TIME_PERIOD on every row (the 3.0 CSV leaves it out).
DATA_URL = f"{API}/2.1/data/IMF.STA,FAS/all?format=csvfile"
# The code lists of the dimensions, (agency, id), latest version, as SDMX-JSON (the 3.0 API serves JSON).
CODELISTS = [
    ("IMF", "CL_COUNTRY"),
    ("IMF.STA", "CL_FAS_INDICATOR"),
    ("IMF", "CL_SECTOR"),
    ("IMF", "CL_SEX"),
    ("IMF.STA", "CL_FAS_TYPE_OF_TRANSFORMATION"),
]
HEADERS = {
    "User-Agent": "data-lab-cache/1.0",
    "Accept": "application/vnd.sdmx.data+csv;version=2.0.0",
}
JSON_HEADERS = {
    "User-Agent": "data-lab-cache/1.0",
    "Accept": "application/vnd.sdmx.structure+json;version=2.0.0",
}
TLS = ssl.create_default_context(cafile=certifi.where())


def files(snapshot: str) -> list[tuple[str, str, dict[str, str], bool]]:
    """(S3 key, URL, request headers, gzip it) of every file in a snapshot."""
    root = f"{PREFIX}/{snapshot}"
    lists = [
        (f"{root}/codelists/{cl}.json", f"{API}/3.0/structure/codelist/{agency}/{cl}/+", JSON_HEADERS, False)
        for agency, cl in CODELISTS
    ]
    return [(f"{root}/fas.csv.gz", DATA_URL, HEADERS, True), *lists]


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
    if all(key in cached for key, *_ in wanted):
        for key, *_ in wanted:
            print(f"cached   {cached[key] / 1e3:9.1f} kB  s3://{bucket}/{key}")
        print(f"snapshot {args.snapshot} is already cached; pick another --snapshot to take a new one")
        return

    for key, url, headers, compress in wanted:
        if args.dry_run:
            print(f"would copy {url}  ->  s3://{bucket}/{key}")
            continue
        request = urllib.request.Request(url, headers=headers)
        with urllib.request.urlopen(request, timeout=600, context=TLS) as resp:  # noqa: S310 (fixed https URL)
            body = resp.read()
        if compress:
            body = gzip.compress(body, compresslevel=9, mtime=0)
        s3.put_object(Bucket=bucket, Key=key, Body=body)
        print(f"copied   {len(body) / 1e3:9.1f} kB  s3://{bucket}/{key}")


if __name__ == "__main__":
    main()
