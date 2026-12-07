"""Shared by the data loaders in this folder: run a DuckDB query and write it to stdout as Parquet.

Framework runs each loader at build time and serves its stdout as the file named by the loader
(owid_energy.parquet.py -> owid_energy.parquet). The input CSVs are public in R2 (bi/publish_input.py).
"""

import sys
import tempfile
from pathlib import Path

import duckdb

INPUT = "https://data.stefanzhelev.com/lab-input"


def csv(name: str, *, all_varchar: bool = False) -> str:
    """read_csv of lab-input/<name>.csv, e.g. csv("practice/orders")."""
    return f"read_csv('{INPUT}/{name}.csv', header = true{', all_varchar = true' if all_varchar else ''})"


def write_parquet(query: str) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "out.parquet"
        duckdb.sql(f"COPY ({query}) TO '{out.as_posix()}' (FORMAT parquet)")
        sys.stdout.buffer.write(out.read_bytes())
