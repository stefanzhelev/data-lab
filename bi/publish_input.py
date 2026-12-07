"""Upload an input file for the BI tools to the public R2 bucket, under lab-input/.

The Evidence, marimo, Observable and Jupyter versions of the dashboards read their files over HTTPS from
https://data.stefanzhelev.com/lab-input/ (the repo keeps no copies). To change one, edit a local copy
and upload it over the old one:

    uv run python bi/publish_input.py /path/to/orders.csv practice/orders.csv
    uv run python bi/publish_input.py --dry-run /path/to/owid_energy.csv energy/owid_energy.csv

The files and their licences:

- practice/orders.csv, practice/customers.csv: synthetic practice data with planted defects, written
  for this repo (example.com addresses only). CC BY 4.0.
- energy/owid_energy.csv: Our World in Data's energy dataset (https://github.com/owid/energy-data),
  with each country's continent from OWID's region list
  (https://ourworldindata.org/grapher/continents-according-to-our-world-in-data). CC BY 4.0,
  © Our World in Data.

energy/owid_energy.csv is a trimmed copy: countries plus `World`, 1985 onwards, 19 of the 130 columns,
the same table as the owid-energy pipeline's mart (dbt/models/owid-energy/). Units: electricity in
TWh, `primary_energy_consumption` in TWh, `energy_per_capita` in kWh per person,
`low_carbon_share_elec` in %, `carbon_intensity_elec` in gCO₂ per kWh, `gdp` in international $
(2011 prices). The latest year is incomplete (fewer countries report). To refresh it:

    curl -sSLo /tmp/energy.csv https://raw.githubusercontent.com/owid/energy-data/master/owid-energy-data.csv
    curl -sSLo /tmp/continents.csv "https://ourworldindata.org/grapher/continents-according-to-our-world-in-data.csv?v=1&csvType=full&useColumnShortNames=true"
    uv run python - <<'EOF'
    import duckdb
    duckdb.sql('''
    COPY (
      SELECT e.country, e.iso_code, coalesce(r.owid_region, CASE WHEN e.country = 'World' THEN 'World' END) AS region,
             e.year, e.population, e.gdp, e.primary_energy_consumption, e.energy_per_capita,
             e.electricity_generation, e.coal_electricity, e.gas_electricity, e.oil_electricity,
             e.nuclear_electricity, e.hydro_electricity, e.wind_electricity, e.solar_electricity,
             e.other_renewable_electricity, e.low_carbon_share_elec, e.carbon_intensity_elec
      FROM read_csv('/tmp/energy.csv') AS e
      LEFT JOIN read_csv('/tmp/continents.csv') AS r ON r.code = e.iso_code
      WHERE e.year >= 1985 AND e.country <> 'Antarctica'
        AND (e.iso_code IS NOT NULL AND NOT starts_with(e.iso_code, 'OWID_') OR e.country = 'World')
      ORDER BY e.country, e.year
    ) TO '/tmp/owid_energy.csv' (HEADER)
    ''')
    EOF
    uv run python bi/publish_input.py /tmp/owid_energy.csv energy/owid_energy.csv

Reads CLOUDFLARE_ACCOUNT_ID, R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY from the environment or the repo's
.env (the R2 token infra/ creates); R2_BUCKET overrides data-lab.
"""

import argparse
import mimetypes
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "static-html" / "scripts"))
from publish_data import load_dotenv, r2  # noqa: E402

PREFIX = "lab-input"
PUBLIC_URL = f"https://data.stefanzhelev.com/{PREFIX}"
CACHE_CONTROL = "public, max-age=300"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("file", type=Path, help="the local file")
    parser.add_argument("name", help="its path under lab-input/, e.g. practice/orders.csv")
    parser.add_argument("--dry-run", action="store_true", help="say what would be uploaded without uploading")
    args = parser.parse_args()
    if not args.file.is_file():
        sys.exit(f"no file {args.file}")

    name = args.name.strip("/")
    url = f"{PUBLIC_URL}/{name}"
    if args.dry_run:
        print(f"(dry run) would upload {args.file} ({args.file.stat().st_size / 1e3:.0f} KB) to {url}")
        return
    load_dotenv()
    bucket = os.environ.get("R2_BUCKET", "data-lab")
    content_type = mimetypes.guess_type(name)[0] or "application/octet-stream"
    if content_type.startswith("text/"):
        content_type += "; charset=utf-8"
    r2().upload_file(
        str(args.file),
        bucket,
        f"{PREFIX}/{name}",
        ExtraArgs={"ContentType": content_type, "CacheControl": CACHE_CONTROL},
    )
    print(f"uploaded {args.file} to {url}")


if __name__ == "__main__":
    main()
