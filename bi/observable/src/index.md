---
title: Stefan Zhelev · Observable
toc: false
---

# Stefan Zhelev · Observable

The [marimo gallery](https://stefanzhelev.com/marimo/) rebuilt in
[Observable Framework](https://observablehq.com/framework/): the same files (from [R2](https://data.stefanzhelev.com/lab-input/), via `bi/publish_input.py`) and
the same SQL, so each dashboard can be compared with its [marimo](https://stefanzhelev.com/marimo/) version
(and the electricity transition with its [Evidence](https://stefanzhelev.com/evidence/) one).

```js
// One card per page. Cards have no screenshot: the image area shows the folder's (or title's) first letter.
const LAB = "https://stefanzhelev.com";
const cards = [
  {
    title: "Customer orders", href: "./practice/customer-orders", folder: "Practice",
    description: "Cleaning, quarantining and reconciling a deliberately messy orders feed.",
    marimo: `${LAB}/marimo/notebooks/practice/customer-orders/`
  },
  {
    title: "Electricity transition", href: "./energy/electricity-transition", folder: "Energy",
    description: "Who is moving off fossil electricity? OWID energy data in six charts.",
    marimo: `${LAB}/marimo/notebooks/energy/electricity-transition/`, evidence: `${LAB}/evidence/energy/electricity-transition/`
  },
  {
    title: "Example", href: "./example",
    description: "Sliders that re-run a query in your browser.",
    marimo: `${LAB}/marimo/notebooks/example/`
  }
];

function card({title, href, folder, description, marimo, evidence}) {
  return html`<div class="card gallery-card">
    <a class="thumb" href=${href} aria-label=${title}><div class="thumb-fallback">${(folder ?? title)[0]}</div></a>
    <div class="body">
      <a class="title" href=${href}>${title}</a>
      <p>${description}</p>
      <div class="meta">
        ${folder ? html`<span class="badge">${folder}</span>` : ""}
        <span class="links"><a href=${marimo}>marimo</a>${evidence ? html` · <a href=${evidence}>Evidence</a>` : ""}</span>
      </div>
    </div>
  </div>`;
}

display(html`<div class="grid grid-cols-3">${cards.map(card)}</div>`);
```

<style>
.gallery-card { padding: 0; overflow: hidden; display: flex; flex-direction: column; }
.gallery-card:hover { border-color: var(--theme-foreground-focus); }
.gallery-card .thumb { display: block; aspect-ratio: 16 / 9; overflow: hidden; border-bottom: solid 1px var(--theme-foreground-faintest); background: var(--theme-background); }
.gallery-card .thumb-fallback { height: 100%; display: flex; align-items: center; justify-content: center; font-size: 2.5rem; font-weight: 600; color: var(--theme-foreground-muted); }
.gallery-card .body { padding: 1rem; display: flex; flex-direction: column; gap: 0.5rem; flex: 1; }
.gallery-card .title { font-weight: 600; font-size: 1.05rem; color: var(--theme-foreground); text-decoration: none; }
.gallery-card .title:hover { color: var(--theme-foreground-focus); }
.gallery-card p { margin: 0; color: var(--theme-foreground-muted); font-size: 0.9rem; line-height: 1.4; }
.gallery-card .meta { margin-top: auto; padding-top: 0.5rem; display: flex; align-items: center; gap: 0.5rem; font-size: 0.8rem; }
.gallery-card .badge { border: solid 1px var(--theme-foreground-faint); border-radius: 999px; padding: 0.1rem 0.5rem; font-family: var(--monospace); color: var(--theme-foreground-muted); }
.gallery-card .links { margin-left: auto; }
</style>
