"""Cache the BIS's CPMI payment statistics (the CPMI_CT topic) in the Hugging Face S3 raw bucket.

The BIS publishes the statistics of the Committee on Payments and Market Infrastructures (the "Red
Book" data, data.bis.org/topics/CPMI_CT) as five datasets, each a bulk download of one zipped CSV
("flat": one row per observation, every dimension written "CODE: Label"). They are replaced in place
when the BIS updates them, so the cache is keyed by the date it was taken (the snapshot), as for the
IMF's, the World Bank's, Epoch AI's and Eurostat's data:

- s3://<bucket>/bis-cpmi-payments/<snapshot>/ct1.csv.gz: WS_CPMI_CT1, the comparative tables
  (indicators made comparable across countries: in USD, per inhabitant, in % of GDP, shares, growth),
  the dataset the dbt models read.
- .../cashless.csv.gz, devices.csv.gz, institut.csv.gz, macro.csv.gz: WS_CPMI_CASHLESS, _DEVICES,
  _INSTITUT and _MACRO, the series the comparative tables are computed from, in local currency.

Each zip's CSV is gzipped here (~42 MB of CSV, ~1.4 MB gzipped), since DuckDB reads .csv.gz but not .zip.
That is the folder the dbt sources read (dbt/models/bis-cpmi-payments/sources/). A snapshot already in
the cache is left as it is.

    uv run --group dbt python dbt/scripts/cpmi_cache_raw.py                        # snapshot dated today (UTC)
    uv run --group dbt python dbt/scripts/cpmi_cache_raw.py --snapshot 2026-12-03  # name it yourself
    uv run --group dbt python dbt/scripts/cpmi_cache_raw.py --dry-run              # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it). Then set `cpmi_snapshot` in dbt_project.yml to the new snapshot.
"""

import argparse
import datetime as dt
import gzip
import io
import os
import ssl
import urllib.request
import zipfile
from pathlib import Path

import boto3
import certifi
from botocore.config import Config

PREFIX = "bis-cpmi-payments"  # the project's folder in the raw bucket
BULK = "https://data.bis.org/static/bulk"
# The datasets of the CPMI_CT topic (data.bis.org/topics/CPMI_CT/data).
DATASETS = ["CT1", "CASHLESS", "DEVICES", "INSTITUT", "MACRO"]
HEADERS = {"User-Agent": "data-lab-cache/1.0"}
TLS = ssl.create_default_context(cafile=certifi.where())


def files(snapshot: str) -> list[tuple[str, str]]:
    """(S3 key, URL) of every file downloaded in a snapshot."""
    return [(f"{PREFIX}/{snapshot}/{name.lower()}.csv.gz", f"{BULK}/WS_CPMI_{name}_csv_flat.zip") for name in DATASETS]


def unzip_csv(body: bytes) -> bytes:
    """The one CSV in a bulk download's zip."""
    with zipfile.ZipFile(io.BytesIO(body)) as z:
        (name,) = [n for n in z.namelist() if n.lower().endswith(".csv")]
        return z.read(name)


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
        request = urllib.request.Request(url, headers=HEADERS)  # noqa: S310 (fixed https URL)
        with urllib.request.urlopen(request, timeout=600, context=TLS) as resp:  # noqa: S310 (fixed https URL)
            csv = unzip_csv(resp.read())
        body = gzip.compress(csv, compresslevel=9, mtime=0)
        s3.put_object(Bucket=bucket, Key=key, Body=body)
        print(f"copied   {len(csv) / 1e6:6.1f} MB -> {len(body) / 1e3:7.1f} kB  s3://{bucket}/{key}")


if __name__ == "__main__":
    main()
