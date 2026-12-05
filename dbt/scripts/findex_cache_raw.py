"""Cache the World Bank's Global Findex Database 2025 and its glossary in the Hugging Face S3 raw bucket.

The World Bank publishes the country-level database as files on its download page
(worldbank.org/en/publication/globalfindex/download-data) and can replace them in place, so the cache
is keyed by the date it was taken (the snapshot), as for the IMF's, Epoch AI's and Eurostat's data:

- s3://<bucket>/world-bank-findex/<snapshot>/findex.csv.gz: GlobalFindexDatabase2025.csv, one row
  per economy (country, region, income group or the world), survey year and population group, one
  column per indicator; gzipped here (~18 MB of CSV, ~4 MB gzipped).
- .../<snapshot>/glossary.xlsx: GlobalFindex2025-glossary.xlsx, the indicators' names and
  definitions, as served, and glossary.csv, the same sheet as CSV (made here with DuckDB's excel
  extension): the dbt source reads the CSV, since DuckDB's read_xlsx hangs on an s3:// path.

That is the folder the dbt sources read (dbt/models/world-bank-findex/sources/). A snapshot already
in the cache is left as it is.

    uv run --group dbt python dbt/scripts/findex_cache_raw.py                        # snapshot dated today (UTC)
    uv run --group dbt python dbt/scripts/findex_cache_raw.py --snapshot 2026-12-03  # name it yourself
    uv run --group dbt python dbt/scripts/findex_cache_raw.py --dry-run              # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it). Then set `findex_snapshot` in dbt_project.yml to the new snapshot.
"""

import argparse
import datetime as dt
import gzip
import os
import ssl
import tempfile
import urllib.request
from pathlib import Path

import boto3
import certifi
import duckdb
from botocore.config import Config

PREFIX = "world-bank-findex"  # the project's folder in the raw bucket
# The files the download page links to (the 2025 edition's folder on thedocs.worldbank.org).
BASE = "https://thedocs.worldbank.org/en/doc/be6615202d1f08a25855c8ac2d615122-0050012025/related"
HEADERS = {"User-Agent": "data-lab-cache/1.0"}
TLS = ssl.create_default_context(cafile=certifi.where())


def files(snapshot: str) -> list[tuple[str, str, bool]]:
    """(S3 key, URL, gzip it) of every file downloaded in a snapshot."""
    root = f"{PREFIX}/{snapshot}"
    return [
        (f"{root}/findex.csv.gz", f"{BASE}/GlobalFindexDatabase2025.csv", True),
        (f"{root}/glossary.xlsx", f"{BASE}/GlobalFindex2025-glossary.xlsx", False),
    ]


def xlsx_to_csv(body: bytes) -> bytes:
    """The first sheet of an .xlsx as CSV, every cell as text."""
    with tempfile.TemporaryDirectory() as tmp:
        src, dst = Path(tmp, "in.xlsx"), Path(tmp, "out.csv")
        src.write_bytes(body)
        con = duckdb.connect()
        con.install_extension("excel")
        con.load_extension("excel")
        con.execute(f"copy (from read_xlsx('{src}', all_varchar = true)) to '{dst}' (header)")
        return dst.read_bytes()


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
    glossary_csv = f"{root}glossary.csv"
    cached = {o["Key"]: o["Size"] for o in s3.list_objects_v2(Bucket=bucket, Prefix=root).get("Contents", [])}
    if all(key in cached for key in [*(k for k, *_ in wanted), glossary_csv]):
        for key in [*(k for k, *_ in wanted), glossary_csv]:
            print(f"cached   {cached[key] / 1e3:9.1f} kB  s3://{bucket}/{key}")
        print(f"snapshot {args.snapshot} is already cached; pick another --snapshot to take a new one")
        return

    for key, url, compress in wanted:
        if args.dry_run:
            print(f"would copy {url}  ->  s3://{bucket}/{key}")
            if key.endswith(".xlsx"):
                print(f"would convert it         ->  s3://{bucket}/{glossary_csv}")
            continue
        request = urllib.request.Request(url, headers=HEADERS)  # noqa: S310 (fixed https URL)
        with urllib.request.urlopen(request, timeout=600, context=TLS) as resp:  # noqa: S310 (fixed https URL)
            body = resp.read()
        if compress:
            body = gzip.compress(body, compresslevel=9, mtime=0)
        s3.put_object(Bucket=bucket, Key=key, Body=body)
        print(f"copied   {len(body) / 1e3:9.1f} kB  s3://{bucket}/{key}")
        if key.endswith(".xlsx"):
            csv = xlsx_to_csv(body)
            s3.put_object(Bucket=bucket, Key=glossary_csv, Body=csv)
            print(f"wrote    {len(csv) / 1e3:9.1f} kB  s3://{bucket}/{glossary_csv}")


if __name__ == "__main__":
    main()
