"""The read queries (dagster/data_lab_dagster/measure.py's reads) on a platform's kept tables, on their own,
recorded as s3://<curated>/data-platforms/<platform>/tpch/sf<scale>/reads/<time>.json:

    uv run --no-sync python data-platforms/reads.py ducklake 10

For when a run's own reads failed (its record's reads has an error): run it on the same hardware, before
another run of the platform replaces its tables. The page uses these where the run's own reads are missing.
"""

import datetime as dt
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dagster"))

from data_lab_dagster import machine, measure  # noqa: E402
from data_lab_dagster.platforms import curated_bucket, prefix, s3_client  # noqa: E402

if __name__ == "__main__":
    platform, scale = sys.argv[1], f"{float(sys.argv[2]):g}"
    started = dt.datetime.now(dt.UTC)
    record = {
        "platform": platform,
        "scale": scale,
        "started": started.isoformat(),
        "machine": {**machine.available(), "compute": machine.compute_location()},
        "reads": measure.reads(platform, scale),
    }
    key = f"{prefix(platform, scale)}/reads/{started:%Y%m%dT%H%M%SZ}.json"
    s3_client().put_object(Bucket=curated_bucket(), Key=key, Body=json.dumps(record, indent=2).encode())
    print(json.dumps(record["reads"]), "->", key)
