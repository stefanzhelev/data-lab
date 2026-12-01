"""Deploy one BI tool to its own Cloudflare Pages project, under its folder of lab.stefanzhelev.com.

    tool          Pages project                     URL
    static-html   stefanzhelev-datalab              /              (has the custom domain)
    evidence      stefanzhelev-datalab-evidence     /evidence/
    marimo        stefanzhelev-datalab-marimo       /marimo/
    observable    stefanzhelev-datalab-observable   /observable/

Every tool deploys on its own, whenever it changes. The root project forwards /evidence/*, /marimo/*
and /observable/* to the tools' projects (bi/static-html/functions/_middleware.js); each tool's
project holds its site under the same folder (evidence/…), so paths are the same on both. The projects
are in infra/cloudflare.tf.

    uv run --env-file .env bi/deploy.py evidence --build   # what `npm run deploy` in bi/<tool> runs
    uv run --env-file .env bi/deploy.py evidence           # deploy an existing build
    ... --dry-run                                          # everything but the uploads

Steps: (build,) put the site under its folder in a staging directory (dist/<tool>/), move files over
Pages' 25 MiB limit (the DuckDB-WASM builds of Evidence and Observable Framework) to R2 behind
data.stefanzhelev.com/lab-assets/<folder>/ and point the site at them, `wrangler pages deploy`.

Environment (from .env):
    CLOUDFLARE_API_TOKEN, CLOUDFLARE_ACCOUNT_ID    Pages deploy (read by wrangler)
    R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY         R2 uploads (Evidence, Observable): the key pair of
                                                   the R2 token infra/ creates, from
                                                   `tofu output` (infra/README.md)
    R2_BUCKET                                      default: data-lab (infra/terraform.tfvars)
A real deploy first checks these are set and that the R2 keys can write, so it fails before building.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

BI = Path(__file__).resolve().parent
REPO = BI.parent
PUBLIC = "https://data.stefanzhelev.com/lab-assets"  # the R2 bucket's public domain + prefix
LIMIT = 25 * 1024 * 1024  # Pages rejects files over 25 MiB
AWS = shutil.which("aws") or "aws"  # the AWS CLI, for R2 (S3-compatible)
ROOT_PROJECT = "stefanzhelev-datalab"  # infra: var.pages_project


@dataclass(frozen=True)
class Tool:
    folder: str  # the site's folder on lab.stefanzhelev.com ("" = the root)
    build: list[str]  # the build command
    cwd: Path  # where it runs (and wrangler, which bundles a functions/ directory there)
    output: Path  # the built site
    large_files: bool  # bundles files over 25 MiB (needs R2)

    @property
    def project(self) -> str:
        return f"{ROOT_PROJECT}-{self.folder}" if self.folder else ROOT_PROJECT


TOOLS = {
    "static-html": Tool("", ["npm", "run", "build"], BI / "static-html", BI / "static-html" / "build", False),
    # prebuild restores its committed source data; deployment.basePath /evidence
    "evidence": Tool("evidence", ["npm", "run", "build"], BI / "evidence", BI / "evidence" / "build", True),
    "marimo": Tool(
        "marimo",
        ["uv", "run", "barnacles", "build", "bi/marimo", "--no-thumbnails"],
        REPO,
        BI / "marimo" / "dist",
        False,
    ),
    "observable": Tool("observable", ["npm", "run", "build"], BI / "observable", BI / "observable" / "dist", True),
}


def run(cmd: list[str], cwd: Path = REPO, **kw) -> subprocess.CompletedProcess:
    where = f"  (in {cwd.relative_to(REPO)})" if cwd != REPO else ""
    print(f"$ {' '.join(cmd)}{where}", flush=True)
    return subprocess.run(cmd, cwd=cwd, check=True, **kw)  # noqa: S603 (fixed commands, no user input)


def r2() -> tuple[dict[str, str], str, str]:
    """The AWS CLI environment for R2, the bucket and the S3 endpoint."""
    env = dict(os.environ)
    env["AWS_ACCESS_KEY_ID"] = os.environ.get("R2_ACCESS_KEY_ID", "")
    env["AWS_SECRET_ACCESS_KEY"] = os.environ.get("R2_SECRET_ACCESS_KEY", "")
    env["AWS_DEFAULT_REGION"] = "auto"
    # R2 doesn't support the newer default checksum headers of AWS CLI v2.
    env["AWS_REQUEST_CHECKSUM_CALCULATION"] = "when_required"
    env["AWS_RESPONSE_CHECKSUM_VALIDATION"] = "when_required"
    bucket = os.environ.get("R2_BUCKET", "data-lab")
    endpoint = f"https://{os.environ.get('CLOUDFLARE_ACCOUNT_ID', '')}.r2.cloudflarestorage.com"
    return env, bucket, endpoint


HOW_TO_R2 = (
    "R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY must be the key pair of the R2 token infra/ creates for the bucket "
    "(object read/write): cd infra && tofu output -raw r2_access_key_id / r2_secret_access_key, "
    "into .env (see infra/README.md)."
)


def check_access(tool: Tool) -> None:
    """Fail before building rather than after: the variables are set and the R2 keys can write."""
    needed = ["CLOUDFLARE_API_TOKEN", "CLOUDFLARE_ACCOUNT_ID"]
    if tool.large_files:
        needed += ["R2_ACCESS_KEY_ID", "R2_SECRET_ACCESS_KEY"]
    missing = [v for v in needed if not os.environ.get(v)]
    if missing:
        hint = HOW_TO_R2 if any(v.startswith("R2_") for v in missing) else "Locally they come from .env."
        sys.exit(f"not set: {', '.join(missing)}. {hint}")
    if not tool.large_files:
        return
    env, bucket, endpoint = r2()
    probe = f"lab-assets/{tool.folder}/.deploy-check"
    write = subprocess.run(  # noqa: S603 (fixed command)
        [AWS, "s3api", "put-object", "--bucket", bucket, "--key", probe, "--endpoint-url", endpoint],
        env=env,
        capture_output=True,
        text=True,
    )
    if write.returncode != 0:
        sys.exit(f"the R2 keys can't write to {bucket}/lab-assets/ ({write.stderr.strip()}). {HOW_TO_R2}")
    subprocess.run(  # noqa: S603 (fixed command)
        [AWS, "s3api", "delete-object", "--bucket", bucket, "--key", probe, "--endpoint-url", endpoint],
        env=env,
        capture_output=True,
    )
    print(f"R2: the keys can write to {bucket}/lab-assets/")


def tool_name(tool: Tool) -> str:
    return next(name for name, t in TOOLS.items() if t is tool)


def stage(tool: Tool, staging: Path) -> Path:
    """The built site under its folder in a fresh staging directory; returns the site's directory there."""
    if not (tool.output / "index.html").is_file():
        sys.exit(f"{tool.output}/index.html missing: build first (--build)")
    shutil.rmtree(staging, ignore_errors=True)
    site = staging / tool.folder if tool.folder else staging
    shutil.copytree(tool.output, site)
    print(f"staged {tool.output.relative_to(REPO)} at {site.relative_to(REPO)}")
    # A tool's own redirects (paths renamed inside its folder) go at the root of its project.
    redirects = BI / tool_name(tool) / "_redirects"
    if tool.folder and redirects.is_file():
        shutil.copy(redirects, staging / "_redirects")
        print(f"staged {redirects.relative_to(REPO)}")
    return site


def move_large_files(staging: Path, site: Path, dry_run: bool) -> None:
    """Upload files over the Pages limit to R2 and point every quoted reference to them there."""
    large = sorted(p for p in site.rglob("*") if p.is_file() and p.stat().st_size > LIMIT)
    if not large:
        return
    env, bucket, endpoint = r2()
    for f in large:
        rel = f.relative_to(staging).as_posix()  # e.g. evidence/_app/immutable/assets/duckdb-eh.wasm
        in_site = f.relative_to(site).as_posix()
        key = f"lab-assets/{rel}"
        url = f"{PUBLIC}/{rel}"
        if dry_run:
            print(f"(dry run) would upload {rel} to R2 {bucket}/{key}")
        else:
            exists = subprocess.run(  # noqa: S603 (fixed command)
                [AWS, "s3api", "head-object", "--bucket", bucket, "--key", key, "--endpoint-url", endpoint],
                env=env,
                capture_output=True,
            )
            if exists.returncode == 0:
                print(f"{key} is already in R2")
            else:
                content_type = "application/wasm" if f.suffix == ".wasm" else "application/octet-stream"
                run(
                    [AWS, "s3", "cp", str(f), f"s3://{bucket}/{key}", "--endpoint-url", endpoint]
                    + ["--content-type", content_type, "--cache-control", "public, max-age=31536000, immutable"],
                    env=env,
                )
        # Point the site's JS at R2: references are absolute (Evidence, /evidence/_app/...) or relative
        # (Observable's import.meta.resolve), so match any quoted string ending in the path in the site.
        pattern = re.compile(r'"[^"\s]*' + re.escape(in_site) + '"')
        hits = 0
        for js in site.rglob("*.js"):
            text = js.read_text(encoding="utf-8", errors="surrogateescape")
            new, n = pattern.subn(f'"{url}"', text)
            if n:
                js.write_text(new, encoding="utf-8", errors="surrogateescape")
                hits += n
        if not hits:
            sys.exit(f"no reference to {in_site} found in the site")
        print(f"moved {rel} to {url} ({hits} references)")
        f.unlink()
    still = [p for p in site.rglob("*") if p.is_file() and p.stat().st_size > LIMIT]
    if still:
        sys.exit("still over the 25 MiB Pages limit:\n" + "\n".join(str(p) for p in still))


def deploy(tool: Tool, staging: Path, dry_run: bool) -> None:
    cmd = ["pages", "deploy", str(staging), f"--project-name={tool.project}", "--branch=main", "--commit-dirty=true"]
    where = tool.cwd.relative_to(REPO).as_posix() or "."
    if dry_run:
        print(f"(dry run) would run: wrangler {' '.join(cmd)}  (in {where})")
        return
    wrangler = ["wrangler"] if shutil.which("wrangler") else ["npx", "--yes", "wrangler@4"]
    run([*wrangler, *cmd], cwd=tool.cwd)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("tool", choices=TOOLS)
    parser.add_argument("--build", action="store_true", help="build the site first (local deploys)")
    parser.add_argument("--dry-run", action="store_true", help="build and stage, but upload nothing")
    args = parser.parse_args()
    tool = TOOLS[args.tool]
    staging = REPO / "dist" / args.tool

    if not args.dry_run:
        check_access(tool)
    if args.build:
        run(tool.build, cwd=tool.cwd)
    site = stage(tool, staging)
    move_large_files(staging, site, args.dry_run)
    deploy(tool, staging, args.dry_run)


if __name__ == "__main__":
    main()
