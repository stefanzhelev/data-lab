"""TPC-H raw files for one scale, once, into the folder every platform copies them from:
s3://<raw>/data-platforms/_tpch/sf<scale>/<table>.parquet (dagster/data_lab_dagster/platforms.py's generate()).

    (cd dbt && uv run --no-sync dbt parse --profiles-dir . --quiet)   # the Dagster code loads dbt's manifest
    uv run --no-sync python data-platforms/generate.py 100

The benchmark's raw step does the same when the files are missing; for large scales run it once on its own,
on a machine with the disk for it (sf100 is ~19 GB of parquet and ~30 GB of DuckDB file while generating),
so no platform's run has to. Not part of any platform's time.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dagster"))

from data_lab_dagster.platforms import generate  # noqa: E402

if __name__ == "__main__":
    generate(f"{float(sys.argv[1]):g}")
