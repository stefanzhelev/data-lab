"""Publish a source's page data, the JSON `npm run sources` writes to .data/<source>/, to R2.

The pages read their data from the R2 bucket behind data.stefanzhelev.com, under lab-data/
(src/lib/data.js): when the site is built (prerendering inlines it) and, for the files behind a
dropdown, in the browser. This replaces s3://<R2_BUCKET>/lab-data/<source>/ with the local folder:
uploads every file, then deletes the ones the new run no longer writes. A source that fails to
build is never published, so the bucket keeps its last good data.

    uv run --group dbt python bi/static-html/scripts/publish_data.py anthropic-economic-index
    uv run --group dbt python bi/static-html/scripts/publish_data.py --dry-run energy eurostat

Reads CLOUDFLARE_ACCOUNT_ID, R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY from the environment or the
repo's .env (the R2 token infra/ creates, as for bi/deploy.py); R2_BUCKET overrides data-lab. The
Dagster pipelines run this after `npm run sources -- <source>` (dagster/data_lab_dagster/pipeline.py).
"""

import argparse
import os
import sys
from pathlib import Path

import boto3
from botocore.config import Config

APP = Path(__file__).resolve().parents[1]  # bi/static-html
DATA = APP / ".data"  # where scripts/sources.mjs writes
PREFIX = "lab-data"  # the folder in the bucket, https://data.stefanzhelev.com/lab-data/<source>/...
# The build reads the files once; browsers fetch the split files, so let them pick up a refresh soon.
CACHE_CONTROL = "public, max-age=300"


def load_dotenv() -> None:
    env = APP.parents[1] / ".env"
    if not env.exists():
        return
    for line in env.read_text().splitlines():
        key, sep, value = line.partition("=")
        if sep and not key.strip().startswith("#"):
            os.environ.setdefault(key.strip(), value.strip().strip("'\""))


def r2():
    return boto3.client(
        "s3",
        endpoint_url=f"https://{os.environ['CLOUDFLARE_ACCOUNT_ID']}.r2.cloudflarestorage.com",
        region_name="auto",
        aws_access_key_id=os.environ["R2_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["R2_SECRET_ACCESS_KEY"],
        # R2 doesn't support the newer default checksum headers.
        config=Config(request_checksum_calculation="when_required", response_checksum_validation="when_required"),
    )


def publish(s3, bucket: str, source: str, dry_run: bool) -> None:
    local = DATA / source
    files = sorted(p for p in local.rglob("*.json")) if local.is_dir() else []
    if not files:
        sys.exit(f"no JSON in {local}: run `npm run sources -- {source}` first")
    keys = {f"{PREFIX}/{source}/{p.relative_to(local).as_posix()}": p for p in files}

    old = set()
    for page in s3.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=f"{PREFIX}/{source}/"):
        old |= {o["Key"] for o in page.get("Contents", [])}
    stale = sorted(old - keys.keys())

    size = sum(p.stat().st_size for p in files)
    if dry_run:
        print(f"(dry run) {source}: would upload {len(files)} files ({size / 1e3:.0f} KB), delete {len(stale)}")
        return
    for key, path in keys.items():
        s3.upload_file(
            str(path), bucket, key, ExtraArgs={"ContentType": "application/json", "CacheControl": CACHE_CONTROL}
        )
    for i in range(0, len(stale), 1000):
        s3.delete_objects(Bucket=bucket, Delete={"Objects": [{"Key": k} for k in stale[i : i + 1000]]})
    where = f"r2://{bucket}/{PREFIX}/{source}/"
    print(f"{source}: uploaded {len(files)} files ({size / 1e3:.0f} KB) to {where}, deleted {len(stale)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("sources", nargs="+", help="folders of sources/ (and .data/)")
    parser.add_argument("--dry-run", action="store_true", help="list what would change without changing it")
    args = parser.parse_args()

    load_dotenv()
    bucket = os.environ.get("R2_BUCKET", "data-lab")
    s3 = r2()
    for source in args.sources:
        publish(s3, bucket, source, args.dry_run)


if __name__ == "__main__":
    main()
