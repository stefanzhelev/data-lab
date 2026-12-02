"""Screenshot pages of a built BI site for the gallery cards on its index page.

Evidence and the static HTML app (`static-html`, SvelteKit, src/routes/<route>/+page.svelte, same rules,
but the image is the page's first chart, or the element marked `data-thumbnail` when it has one): run by hand after
`npm run build`, then commit the images (CI takes no screenshots). Each Evidence page is a folder,
pages/<route>/index.md, and its images are written next to it (thumbnail.png for the light theme,
thumbnail-dark.png); pages without them show the defaults in static/.

    cd bi/evidence && npm run build && cd ../..
    uv run bi/thumbnails.py evidence                                # every page
    uv run bi/thumbnails.py evidence energy/electricity-transition  # one or more pages

Serves the build under its base path (Evidence at /evidence/, the static HTML app at the root), loads
each page, hides the site's header and sidebar, and screenshots the top of the page at 16:9. Uses the Chromium that
`uv run playwright install chromium` installs (or `barnacles install-browser`).
"""

from __future__ import annotations

import base64
import functools
import http.server
import shutil
import sys
import tempfile
import threading
from dataclasses import dataclass
from pathlib import Path

from playwright.sync_api import sync_playwright

BI = Path(__file__).resolve().parent
WIDTH = 640  # same size as the barnacles thumbnails (16:9)
HEIGHT = 360
STYLED = "[...document.querySelectorAll('link[rel=stylesheet]')].every(l => l.sheet)"  # every stylesheet loaded
# Load every image now, retrying failures, including those only shown in the other theme (hidden ones
# are fetched late, when the theme changes, and the local server sometimes drops a request).
PRELOAD = """async () => Promise.all([...document.images].map(async (img) => {
    for (let i = 0; i < 3; i++) {
        const copy = new Image();
        copy.src = img.currentSrc || img.src;
        try { await copy.decode(); return; } catch { await new Promise((r) => setTimeout(r, 200)); }
    }
}))"""


@dataclass(frozen=True)
class Site:
    project: Path  # the tool's folder under bi/
    build: str  # build output folder, relative to project
    base: str  # base path the build is served under ("" = the root)
    pages: str  # folder of the markdown pages, relative to project
    content: str  # CSS selector of what to screenshot (the first match): the page content, or a chart
    hide: str  # CSS selectors to hide (header, sidebar, table of contents)
    themes: tuple[str, ...]  # html[data-theme] values to screenshot; "" = the site's only theme
    trailing_slash: bool  # page URLs end in "/" (Evidence) or not (Observable: page.html)
    next_to_page: bool  # write pages/<route>/thumbnail[-dark].png (Evidence) or <build>/thumbnails/
    page_glob: str = "*.md"  # the page files under `pages`; index.md and +page.svelte are their folder's page


SITES = {
    "evidence": Site(
        project=BI / "evidence",
        build="build",
        base="evidence",
        pages="pages",
        content="article",
        hide="header, aside, nav, .toc, [class*='sidebar']",
        themes=("dark", "light"),
        trailing_slash=True,
        next_to_page=True,
    ),
    "static-html": Site(
        project=BI / "static-html",
        build="build",
        base="",
        pages="src/routes",
        content=".panel:has(.chart)",  # the page's first chart
        hide="header, .export-buttons",
        themes=("dark", "light"),
        trailing_slash=True,
        next_to_page=True,
        page_glob="+page.svelte",
    ),
}


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    """Static files, with /page served from page.html (Framework's clean URLs) and no request log."""

    def translate_path(self, path: str) -> str:
        local = super().translate_path(path)
        if not Path(local).exists() and Path(local + ".html").is_file():
            return local + ".html"
        return local

    def log_message(self, *args) -> None:
        pass


def routes(site: Site) -> list[str]:
    """Every page except the site's index, e.g. 'practice/customer-orders' (from
    pages/practice/customer-orders/index.md, src/practice/customer-orders.md or
    src/routes/practice/customer-orders/+page.svelte)."""
    root = site.project / site.pages
    found = set()
    for p in root.rglob(site.page_glob):
        rel = p.relative_to(root)
        if rel.parts[0].startswith((".", "_")) or rel.parts[0] == "data":  # Observable's src/data/
            continue
        route = (rel.parent if p.name in ("index.md", "+page.svelte") else rel.with_suffix("")).as_posix()
        if route != ".":
            found.add(route)
    return sorted(found)


def targets(site: Site, route: str) -> dict[str, Path]:
    """Where a page's screenshots go, by theme."""
    if site.next_to_page:
        folder = site.project / site.pages / route
        return {theme: folder / f"thumbnail{'' if theme == 'light' else '-dark'}.png" for theme in site.themes}
    name = route.replace("/", "-")
    out = site.project / site.build / "thumbnails"
    return {theme: out / f"{name}{'' if theme == 'light' else '-dark'}.png" for theme in site.themes}


def main(name: str, only: list[str]) -> None:
    site = SITES[name]
    build = site.project / site.build
    if not (build / "index.html").is_file():
        raise SystemExit(f"{build} has no build; build the {name} site first")
    pages = routes(site)
    if only:
        only = [r.strip("/") for r in only]
        unknown = sorted(set(only) - set(pages))
        if unknown:
            raise SystemExit(f"no such page: {', '.join(unknown)}; pages: {', '.join(pages)}")
        pages = only
    if not site.next_to_page:
        (build / "thumbnails").mkdir(exist_ok=True)

    with tempfile.TemporaryDirectory() as root:
        # Builds only work under their base path, so serve this one at /<base>/ (or at the root).
        shutil.copytree(build, Path(root) / site.base, ignore=shutil.ignore_patterns("thumbnails"), dirs_exist_ok=True)
        handler = functools.partial(QuietHandler, directory=root)
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        base = f"http://127.0.0.1:{server.server_port}" + (f"/{site.base}" if site.base else "")
        try:
            with sync_playwright() as p:
                browser = p.chromium.launch()
                page = browser.new_page(viewport={"width": 720, "height": 900}, device_scale_factor=2)
                for route in pages:
                    url = f"{base}/{route}{'/' if site.trailing_slash else ''}"
                    for _attempt in range(3):  # the local server sometimes drops a query file or stylesheet
                        page.goto(url, wait_until="networkidle")
                        page.wait_for_timeout(2500)  # charts finish rendering after the queries
                        styled = page.evaluate(STYLED)
                        if styled and not page.get_by_text("Application Error").count():
                            break
                    else:
                        raise SystemExit(f"{route}: the page shows an error, not saving its thumbnail")
                    page.evaluate(PRELOAD)
                    page.add_style_tag(content=f"{site.hide} {{ display: none !important; }}")
                    page.wait_for_timeout(300)
                    # A page can pick its card image with a data-thumbnail attribute (e.g. a tier list):
                    # all of that element, alone on the page background (the rest of the page is hidden)
                    # and centred in the 16:9 frame, on a wider page so it is less tall. Otherwise the
                    # site's `content` (a page's first chart), cut to 16:9 from the top.
                    chosen = page.locator("[data-thumbnail]")
                    whole = chosen.count() > 0
                    page.set_viewport_size({"width": 1280 if whole else 720, "height": 900})
                    target = chosen.first if whole else page.locator(site.content).first
                    if whole:
                        page.add_style_tag(
                            content="body * { visibility: hidden !important; }"
                            " [data-thumbnail], [data-thumbnail] * { visibility: visible !important; }"
                        )
                    # The clip is in viewport coordinates: bring the target (e.g. a chart further down
                    # the page) on screen first, so all of it is in the shot.
                    target.evaluate("(e, whole) => e.scrollIntoView({block: whole ? 'center' : 'start'})", whole)
                    page.wait_for_timeout(800)  # charts draw when they get a size
                    box = target.bounding_box()
                    pad = 16  # a small margin around the content, like the barnacles thumbnails
                    width, height = box["width"] + 2 * pad, box["height"] + 2 * pad
                    if whole and height > width * HEIGHT / WIDTH:  # too tall: widen around it to 16:9
                        width = height * WIDTH / HEIGHT
                    height = width * HEIGHT / WIDTH
                    x = max(box["x"] + box["width"] / 2 - width / 2, 0)
                    y = max(box["y"] + box["height"] / 2 - height / 2 if whole else box["y"] - pad, 0)
                    # in page coordinates, with full_page below: a clip can then reach past the viewport
                    # (a target at the end of the page can't be scrolled to the middle)
                    sx, sy = page.evaluate("[window.scrollX, window.scrollY]")
                    clip = {"x": x + sx, "y": y + sy, "width": width, "height": height}
                    written = []
                    for theme, path in targets(site, route).items():
                        if theme:
                            page.evaluate("t => document.documentElement.setAttribute('data-theme', t)", theme)
                            page.wait_for_timeout(800)  # charts re-colour on a theme change
                        # 2x, then scaled down: sharper
                        page.screenshot(path=path, clip=clip, full_page=True, scale="device")
                        _resize(browser, path)
                        written.append(path.relative_to(site.project).as_posix())
                    print(f"  {route} -> {', '.join(written)}")
                browser.close()
        finally:
            server.shutdown()


def _resize(browser, path: Path) -> None:
    """Scale a screenshot to WIDTH x HEIGHT with the browser (no image library needed)."""
    data = base64.b64encode(path.read_bytes()).decode()
    page = browser.new_page(viewport={"width": WIDTH, "height": HEIGHT})
    page.set_content(
        f"<body style='margin:0'><img src='data:image/png;base64,{data}' "
        f"style='width:{WIDTH}px;height:{HEIGHT}px;object-fit:cover;object-position:top;display:block'></body>"
    )
    page.screenshot(path=path)
    page.close()


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in SITES:
        raise SystemExit(f"usage: uv run bi/thumbnails.py {{{'|'.join(SITES)}}} [page ...]")
    main(sys.argv[1], sys.argv[2:])
