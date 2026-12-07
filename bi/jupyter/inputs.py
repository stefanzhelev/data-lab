"""The practice notebooks' input files, from R2, and where their outputs go.

customers.csv and orders.csv are public at https://data.stefanzhelev.com/lab-input/practice/
(bi/publish_input.py). Importing this module downloads them once into .input/ next to it, so the
notebooks can read them as local files; outputs go to output/. Both folders are gitignored.

    from inputs import OUTPUT, RAW   # RAW / "orders.csv" is a local file
"""

from __future__ import annotations

import ssl
import urllib.request
from pathlib import Path

URL = "https://data.stefanzhelev.com/lab-input/practice"
FILES = ("customers.csv", "orders.csv")
# Cloudflare, in front of R2, refuses urllib's default User-Agent (403).
HEADERS = {"User-Agent": "data-lab practice notebooks (python urllib)"}
HERE = Path(__file__).resolve().parent
RAW = HERE / ".input"
OUTPUT = HERE / "output"


def fetch(refresh: bool = False) -> Path:
    """Download the files missing from RAW (all of them with refresh=True); return RAW."""
    try:
        import certifi

        tls = ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        tls = ssl.create_default_context()
    RAW.mkdir(exist_ok=True)
    for name in FILES:
        path = RAW / name
        if refresh or not path.exists():
            request = urllib.request.Request(f"{URL}/{name}", headers=HEADERS)  # noqa: S310 (fixed https URL)
            with urllib.request.urlopen(request, context=tls, timeout=30) as response:  # noqa: S310
                body = response.read()
            path.write_bytes(body)  # byte for byte: the notebooks test the raw text
    return RAW


fetch()
