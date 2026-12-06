"""Cache the Eurostat API responses the EU energy report reads, byte for byte, in the Hugging Face S3 raw bucket.

Eurostat replaces its datasets in place, with no versions, so the cache is keyed by the date it was
taken (the snapshot), as for the AI adoption datasets: each energy dataset (only the series the page
uses, as SDMX-CSV) goes to s3://<bucket>/eurostat-energy/<snapshot>/<table>.csv, the code lists to
.../codelists/<LIST>.tsv and the table of contents to .../toc.txt: the folder the dbt sources read
(dbt/models/eurostat-energy/sources/). A snapshot already in the cache is left as it is. The Dagster
job eurostat_energy_job runs this as its first step.

    uv run --group dbt python dbt/scripts/euen_cache_raw.py                        # snapshot dated today (UTC)
    uv run --group dbt python dbt/scripts/euen_cache_raw.py --snapshot 2026-12-06  # name it yourself
    uv run --group dbt python dbt/scripts/euen_cache_raw.py --dry-run              # list what would be copied

Reads DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY and DATALAB_S3_SECRET_ACCESS_KEY from the
environment or the repo's .env; DATALAB_S3_RAW_BUCKET overrides the bucket (default data-lab-raw, as
the dbt sources read it). Set `euen_snapshot` in dbt_project.yml to build from a new snapshot outside Dagster.
"""

# ruff: noqa: E501 (FILES: the API URLs, which select the series by long keys, one per line)

import argparse
import datetime as dt
import os
import ssl
import urllib.request
from pathlib import Path

import boto3
import certifi
from botocore.config import Config
from botocore.exceptions import ClientError

PREFIX = "eurostat-energy"  # the project's folder in the raw bucket
API = "https://ec.europa.eu/eurostat/api/dissemination"
# The file in the snapshot -> what the API serves for it. A dataset's URL selects the series the page
# draws (its key, e.g. A.PPRD+IMP+...KTOE.), as the page's SQL used to request them live.
FILES = {
    "codelists/GEO.tsv": API + "/sdmx/2.1/codelist/ESTAT/GEO/latest?format=TSV&lang=en",
    "codelists/NRG_BAL.tsv": API + "/sdmx/2.1/codelist/ESTAT/NRG_BAL/latest?format=TSV&lang=en",
    "codelists/NRG_PRC.tsv": API + "/sdmx/2.1/codelist/ESTAT/NRG_PRC/latest?format=TSV&lang=en",
    "codelists/SIEC.tsv": API + "/sdmx/2.1/codelist/ESTAT/SIEC/latest?format=TSV&lang=en",
    "nrg_bal_s.csv": API
    + "/sdmx/2.1/data/nrg_bal_s/A.PPRD+IMP+EXP+GAE+FC_E+FC_IND_E+FC_TRA_E+FC_OTH_HH_E+FC_OTH_CP_E+FC_OTH_AF_E.TOTAL+C0000X0350-0370+P1000+S2000+G3000+O4000XBIO+RA000+N900H+E7000+H8000+W6100_6220.KTOE.?format=SDMX-CSV&compressed=false",
    "nrg_cb_cosm.csv": API
    + "/sdmx/2.1/data/nrg_cb_cosm/M.IMP.VOL_THS_BBL+AVGPRC_USD_BBL.?format=SDMX-CSV&compressed=false",
    "nrg_cb_gasm.csv": API
    + "/sdmx/2.1/data/nrg_cb_gasm/M.IPRD+IMP+IC_OBS.G3000.TJ_GCV.?format=SDMX-CSV&compressed=false",
    "nrg_cb_h2.csv": API
    + "/sdmx/2.1/data/nrg_cb_h2/A.IPRD+IMP+EXP+IC_OBS+TI_RPI_RI+TI_AMMP+FC_NE+FC_E.HYD+AMM.TJ.?format=SDMX-CSV&compressed=false",
    "nrg_cb_oilm.csv": API
    + "/sdmx/2.1/data/nrg_cb_oilm/M.GID_OBS.O4652+O4671+O4661+O4630+O4680.THS_T.?format=SDMX-CSV&compressed=false",
    "nrg_cb_pem.csv": API
    + "/sdmx/2.1/data/nrg_cb_pem/M.TOTAL+C0000+G3000+O4000XBIO+N9000+RA100+RA200+RA300+RA400+CF_R+CF_NR_OTH+X9900.GWH.?format=SDMX-CSV&compressed=false",
    "nrg_cb_rw.csv": API
    + "/sdmx/2.1/data/nrg_cb_rw/A.IPRD.R5110-5150_W6000RI+R5200+R5300+RA600+RA410+RA200+W6210.TJ.?format=SDMX-CSV&compressed=false",
    "nrg_cb_sff.csv": API
    + "/sdmx/2.1/data/nrg_cb_sff/A.IPRD+IMP+IC_CAL.C0100+C0200.THS_T.?format=SDMX-CSV&compressed=false",
    "nrg_cb_sffm.csv": API + "/sdmx/2.1/data/nrg_cb_sffm/M.GID_OBS.C0100+C0200.THS_T.?format=SDMX-CSV&compressed=false",
    "nrg_chdd_a.csv": API + "/sdmx/2.1/data/nrg_chdd_a/A...?format=SDMX-CSV&compressed=false",
    "nrg_chdd_m.csv": API + "/sdmx/2.1/data/nrg_chdd_m/M...?format=SDMX-CSV&compressed=false",
    "nrg_d_hhq.csv": API
    + "/sdmx/2.1/data/nrg_d_hhq/A.FC_OTH_HH_E+FC_OTH_HH_E_SH+FC_OTH_HH_E_SC+FC_OTH_HH_E_WH+FC_OTH_HH_E_CK+FC_OTH_HH_E_LE+FC_OTH_HH_E_OE.TOTAL+SFF_P1000_S2000+G3000+O4000+RA000+RA600+E7000+H8000.TJ.?format=SDMX-CSV&compressed=false",
    "nrg_ind_eff.csv": API
    + "/sdmx/2.1/data/nrg_ind_eff/A.PEC_EED+FEC_EED+PEC_DT2030+FEC_DT2030.MTOE.?format=SDMX-CSV&compressed=false",
    "nrg_ind_ei.csv": API + "/sdmx/2.1/data/nrg_ind_ei/A.EI_GDP_PPS.KGOE_TEUR_PPS.?format=SDMX-CSV&compressed=false",
    "nrg_ind_fecf.csv": API + "/sdmx/2.1/data/nrg_ind_fecf/A....?format=SDMX-CSV&compressed=false",
    "nrg_ind_ffgae.csv": API + "/sdmx/2.1/data/nrg_ind_ffgae/A..?format=SDMX-CSV&compressed=false",
    "nrg_ind_id.csv": API
    + "/sdmx/2.1/data/nrg_ind_id/A.TOTAL+C0000X0350-0370+G3000+O4000XBIO..?format=SDMX-CSV&compressed=false",
    "nrg_ind_idooil.csv": API + "/sdmx/2.1/data/nrg_ind_idooil/A....?format=SDMX-CSV&compressed=false",
    "nrg_ind_psth2.csv": API
    + "/sdmx/2.1/data/nrg_ind_psth2/A.NG+OIL_PP+SF+REN+NRW+ELC_ELCYS+ELC_OTH+OTH.HYD.TJ.?format=SDMX-CSV&compressed=false",
    "nrg_ind_ren.csv": API
    + "/sdmx/2.1/data/nrg_ind_ren/A.REN+REN_TRA+REN_ELC+REN_HEAT_CL..?format=SDMX-CSV&compressed=false",
    "nrg_inf_bt.csv": API + "/sdmx/2.1/data/nrg_inf_bt/A.CAP_BAP.BA100.MW.?format=SDMX-CSV&compressed=false",
    "nrg_inf_epc.csv": API
    + "/sdmx/2.1/data/nrg_inf_epc/A.TOTAL+C0000+G3000+O4000+N9000+RA100+RA300+RA420+R5000_W6000.CAP_NET_ELC.TOTAL.MW.?format=SDMX-CSV&compressed=false",
    "nrg_inf_epcrw.csv": API
    + "/sdmx/2.1/data/nrg_inf_epcrw/A.RA100+RA200+RA310+RA320+RA420+R5100+R5300+W6000.CAP_NET_ELC.MW.?format=SDMX-CSV&compressed=false",
    "nrg_inf_stcs.csv": API + "/sdmx/2.1/data/nrg_inf_stcs/A...?format=SDMX-CSV&compressed=false",
    "nrg_pc_202.csv": API
    + "/sdmx/2.1/data/nrg_pc_202/S.G3000.GJ20-199.KWH.I_TAX+X_TAX.EUR+PPS.?format=SDMX-CSV&compressed=false",
    "nrg_pc_202_c.csv": API
    + "/sdmx/2.1/data/nrg_pc_202_c/A.NRG_SUP+NETC+TAX_FEE_LEV_CHRG+VAT.GJ20-199.EUR.KWH.?format=SDMX-CSV&compressed=false",
    "nrg_pc_203.csv": API
    + "/sdmx/2.1/data/nrg_pc_203/S.G3000.GJ10000-99999.KWH.X_VAT.EUR.?format=SDMX-CSV&compressed=false",
    "nrg_pc_204.csv": API
    + "/sdmx/2.1/data/nrg_pc_204/S.E7000.KWH2500-4999.KWH.I_TAX+X_TAX.EUR+PPS.?format=SDMX-CSV&compressed=false",
    "nrg_pc_204_c.csv": API
    + "/sdmx/2.1/data/nrg_pc_204_c/A.KWH2500-4999.NRG_SUP+NETC+TAX_FEE_LEV_CHRG+VAT.EUR.?format=SDMX-CSV&compressed=false",
    "nrg_pc_205.csv": API
    + "/sdmx/2.1/data/nrg_pc_205/S.E7000.MWH500-1999.KWH.X_VAT.EUR.?format=SDMX-CSV&compressed=false",
    "nrg_stk_oem.csv": API + "/sdmx/2.1/data/nrg_stk_oem/M.STK_EUE_DIR.NR.?format=SDMX-CSV&compressed=false",
    "nrg_ti_gas.csv": API + "/sdmx/2.1/data/nrg_ti_gas/A.G3000..TJ_GCV.EU27_2020?format=SDMX-CSV&compressed=false",
    "toc.txt": API + "/catalogue/toc/txt?lang=en",
}
# certifi's CA bundle: ec.europa.eu's chain ends in GlobalSign Root R46, which the trust store of
# uv's standalone Python doesn't have.
TLS = ssl.create_default_context(cafile=certifi.where())
HEADERS = {"User-Agent": "data-lab raw cache (python urllib)"}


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

    for name, url in FILES.items():
        key = f"{PREFIX}/{args.snapshot}/{name}"
        try:
            size = s3.head_object(Bucket=bucket, Key=key)["ContentLength"]
            print(f"cached   {size / 1e6:8.1f} MB  s3://{bucket}/{key}")
            continue
        except ClientError as e:
            if e.response["Error"]["Code"] not in ("404", "NoSuchKey", "NotFound"):
                raise
        if args.dry_run:
            print(f"would copy {url}")
            continue
        request = urllib.request.Request(url, headers=HEADERS)  # noqa: S310 (fixed https URL)
        with urllib.request.urlopen(request, timeout=600, context=TLS) as resp:  # noqa: S310 (fixed https URL)
            body = resp.read()
        s3.put_object(Bucket=bucket, Key=key, Body=body)
        print(f"copied   {len(body) / 1e6:8.1f} MB  s3://{bucket}/{key}")


if __name__ == "__main__":
    main()
