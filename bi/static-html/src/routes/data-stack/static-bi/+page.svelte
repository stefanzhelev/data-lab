<script>
	// Static BI as code: Evidence, Observable Framework, marimo and the static HTML app compared on
	// the same dashboard (Electricity transition). The content and measurements are in tools.js.
	import PageTitle from '#lib/PageTitle.svelte';
	import Chart from '#lib/Chart.svelte';
	import { axis, tooltip } from '#lib/echarts.js';
	import Logo from '#lib/Logo.svelte';
	import TierList from './TierList.svelte';
	import Flow from './Flow.svelte';
	import { CRITERIA, MAX, OTHERS, TOOLS, firstChart, rank, total, transfer } from './tools.js';

	/** @param {string} tool @param {string} criterion */
	const score = (tool, criterion) => /** @type {import('./tools.js').Criterion} */ (CRITERIA.find((c) => c.key === criterion)).scores[tool];

	/** Inline `code` in the scorecard's text. @param {string} s */
	const parts = (s) => s.split('`').map((text, i) => ({ text, code: i % 2 === 1 }));

	/**
	 * A horizontal bar per tool, one colour (a single series), the value at the end of each bar.
	 * @param {{columns: string[], rows: any[][]}} t @param {string} y @param {string} title @param {(v: number) => string} fmt
	 */
	const bars = (t, y, title, fmt) => (/** @type {import('#lib/palette.js').Palette} */ p) => ({
		dataset: { dimensions: t.columns, source: t.rows },
		grid: { left: 8, right: 56, top: 8, bottom: 36, containLabel: true },
		tooltip: tooltip(p, { trigger: 'item', valueFormatter: fmt }),
		xAxis: axis(p, { name: title, nameLocation: 'middle', nameGap: 26, splitNumber: 3, axisLabel: { color: p.muted, hideOverlap: true } }),
		yAxis: axis(p, { type: 'category', inverse: true }),
		series: [
			{
				type: 'bar',
				encode: { x: y, y: 'tool' },
				name: title,
				barWidth: '55%',
				itemStyle: { color: p.brand, borderRadius: [0, 4, 4, 0] },
				label: { show: true, position: 'right', color: p.text, formatter: (/** @type {any} */ d) => fmt(d.value[t.columns.indexOf(y)]) }
			}
		]
	});
</script>

<PageTitle />

<p class="lede">
	<strong>Dashboards as code, delivered as files.</strong> Four ways to build a dashboard where every chart is code in Git, an
	AI agent can make and check a change from a terminal, and what a visitor loads is static files on any host. All four built
	the same dashboard from the same data, so they are compared on results, not feature lists.
</p>

<aside class="callout">
	<strong>Not one size fits all.</strong>
	Static dashboards fit when data changes on a schedule, the audience is broad or public, and changes go through pull requests.
	They fit badly when business users explore ad hoc, data must be live, or rows must be filtered per viewer: the data ships to
	the browser, so anyone who can open the page can read all of it. There a server-backed BI tool belongs in the stack, often
	next to a static one that serves the reports everyone reads.
</aside>

<h2>Static vs dynamic BI tools</h2>
<p>
	The difference is when the queries run. In Power BI or Tableau, the analyst first chooses how a report reaches its data. With
	imported data (Import mode in Power BI, an extract in Tableau), the BI tool loads a copy of the data into its own model, refreshes
	it on a schedule, and queries that copy as people explore. With a live connection (DirectQuery in Power BI, a live connection in
	Tableau), the data stays in the warehouse, and every view, filter and click sends a new query to it. Either way, the queries run
	while people read, on a BI server that has to stay up.
</p>
<p>
	Static BI runs the queries once, in a build step before anyone opens the page. The build exports only the numbers the charts and
	their toggles need, and writes the dashboard out as ordinary HTML and data files that any web host can serve. While people read,
	nothing queries the data.
</p>
<Flow />
<p>
	Because a static dashboard is only code and files, building one doesn’t have to go through a data analyst. Once the workflow is
	set up, anyone in the organization can ask an AI agent for a dashboard. The agent writes it, saves it in Git and publishes it, and
	the next person can reuse or change it the same way.
</p>

<h2>What qualifies</h2>
<p>Three rules decide what is in the ranking. Most BI tools fail the second.</p>
<ol class="rules">
	<li><strong>Every dashboard is code.</strong> Queries, layout and charts are text files in Git, reviewed in pull requests.</li>
	<li>
		<strong>Static files at browse time.</strong> The build produces files; viewing a dashboard needs no server, database or
		kernel, only a file host or CDN. Computing in the visitor's browser is allowed.
	</li>
	<li>
		<strong>An agent can close the loop.</strong> Edit, build, check and preview from a terminal, without clicking through a UI.
	</li>
</ol>

<h2>Same data, same brief</h2>
<p>
	The <a href="https://github.com/owid/energy-data">Our World in Data energy dataset</a> (8,700 rows, one CSV in the repo) and one
	brief: four KPI tiles; world electricity by source (line); one country's mix with a country picker (stacked area); wind and solar
	leaders (bar); energy use against wealth (scatter); decarbonisation by decade (heatmap); a searchable table. Each build uses the
	same SQL.
</p>
<div class="panel table-wrap">
	<table class="builds">
		<thead>
			<tr><th>Build</th><th>How it works</th><th>Page source</th><th>Links</th></tr>
		</thead>
		<tbody>
			{#each TOOLS as t (t.key)}
				<tr>
					<th scope="row"><span class="tool-name"><Logo key={t.key} />{t.name}</span><span class="version">{t.version}</span></th>
					<td>{t.how}</td>
					<td class="nowrap-ish">{t.lines}</td>
					<td class="links">
						<a href={t.demo} target="_blank" rel="noopener external">Live demo ↗</a>
						{#each t.code as c (c.href)}
							<a href={c.href} target="_blank" rel="noopener">{c.label} code ↗</a>
						{/each}
					</td>
				</tr>
			{/each}
		</tbody>
	</table>
</div>

<h2>Load behaviour, measured</h2>
<p>
	One cold-cache visit per live page in headless Chromium on 1 December 2026, counting everything the page and its workers
	downloaded (compressed) until the charts were drawn. Times depend on the network; the ratios hold.
</p>
<div class="pair">
	<div class="panel">
		<p class="chart-title">Downloaded on a first visit</p>
		<Chart
			name="static-bi-transfer"
			data={transfer}
			label="Megabytes downloaded on a first visit: static HTML 0.3, Evidence 12.9, Observable 8.2, marimo 34.4"
			option={bars(transfer, 'mb', 'MB transferred', (v) => `${v < 1 ? v.toFixed(2) : v.toFixed(1)} MB`)}
		/>
	</div>
	<div class="panel">
		<p class="chart-title">Time to the first chart</p>
		<Chart
			name="static-bi-first-chart"
			data={firstChart}
			label="Seconds to the first chart: static HTML 0.4, Evidence 1.1, Observable 2.1, marimo 18.8"
			option={bars(firstChart, 'seconds', 'Seconds', (v) => `${v.toFixed(1)} s`)}
		/>
	</div>
</div>
<div class="panel table-wrap">
	<table>
		<thead><tr><th>Build</th><th class="num">MB</th><th class="num">Requests</th><th class="num">First chart</th><th>What loads</th></tr></thead>
		<tbody>
			{#each TOOLS as t (t.key)}
				<tr>
					<th scope="row">{t.name}</th>
					<td class="num">{t.mb.toFixed(2)}</td>
					<td class="num">{t.requests}</td>
					<td class="num">{t.firstChart.toFixed(1)} s</td>
					<td>{t.loads}</td>
				</tr>
			{/each}
		</tbody>
	</table>
</div>

<h2 id="scorecard">Scorecard</h2>
<p>Seven criteria, scored 1 to 5 for this use case: dashboards as code, static at browse time, edited with agents.</p>
<div class="panel table-wrap">
	<table class="scorecard">
		<thead>
			<tr>
				<th>Criterion</th>
				{#each TOOLS as t (t.key)}<th><span class="tool-name"><Logo key={t.key} />{t.name}</span></th>{/each}
			</tr>
		</thead>
		<tbody>
			{#each CRITERIA as c (c.key)}
				<tr>
					<th scope="row">{c.name}<span class="question">{c.question}</span></th>
					{#each TOOLS as t (t.key)}
						{@const [n, why] = score(t.key, c.key)}
						<td>
							<span class="dots" role="img" aria-label="{n} out of 5">
								{#each [1, 2, 3, 4, 5] as i (i)}<span class:on={i <= n}></span>{/each}
							</span>
							<span class="why">{#each parts(why) as part, i (i)}{#if part.code}<code>{part.text}</code>{:else}{part.text}{/if}{/each}</span>
						</td>
					{/each}
				</tr>
			{/each}
			<tr class="total">
				<th scope="row">Total</th>
				{#each TOOLS as t (t.key)}<td><strong>{total(t.key)}</strong> / {MAX}</td>{/each}
			</tr>
		</tbody>
	</table>
</div>

<h2>The ranking</h2>
<p>
	Close scores on purpose: each one wins a criterion the others lose. Evidence and Observable tie; Evidence is listed first for
	its more finished, dashboard-like feel. Pick by scenario, below, more than by total.
</p>
{#each TOOLS as t (t.key)}
	<h3 id="rank-{t.key}" class="tool-name"><Logo key={t.key} size={28} />{rank(t.key)}. {t.name} <span class="score">{total(t.key)} / {MAX}</span></h3>
	<p class="verdict">{t.verdict}</p>
	<p>{t.strength}</p>
	<p><strong>Trade-off.</strong> {t.tradeoff}</p>
	<p><strong>Reach for it for</strong> {t.when.charAt(0).toLowerCase() + t.when.slice(1)}</p>
	<p class="links">
		<a href={t.demo} target="_blank" rel="noopener external">Live demo ↗</a>
		{#each t.code as c (c.href)}<a href={c.href} target="_blank" rel="noopener">{c.label} code ↗</a>{/each}
	</p>
{/each}

<h2>Where each fits in the stack</h2>
<p>The modern data stack has room for more than one of these, and for a server-backed tool beside them.</p>
<div class="panel table-wrap">
	<table>
		<thead><tr><th>Scenario</th><th>Reach for</th><th>Why</th></tr></thead>
		<tbody>
			<tr>
				<td>Public data story, report embedded in a product or docs site, many readers</td>
				<td>Static HTML</td>
				<td>Fastest load, no runtime dependencies, full control of the look</td>
			</tr>
			<tr>
				<td>Analysts own recurring reports in SQL on top of dbt or DuckDB</td>
				<td>Evidence</td>
				<td>Least code per page, polished components, SQL in the browser for inputs</td>
			</tr>
			<tr>
				<td>Custom interactive visuals, explainers, data journalism</td>
				<td>Observable Framework</td>
				<td>Reactive JS, Plot and D3; data loaders in any language</td>
			</tr>
			<tr>
				<td>Python team sharing models and what-if tools</td>
				<td>marimo</td>
				<td>The notebook is the app; viewers run real Python</td>
			</tr>
			<tr>
				<td>Business users ask new questions daily; live data; per-viewer permissions</td>
				<td>A server-backed tool</td>
				<td>Static files can't hide rows or query fresh data (see below)</td>
			</tr>
		</tbody>
	</table>
</div>

<h2>Popular alternatives with a different runtime</h2>
<p>
	Out of the ranking because they need a server at browse time, not because they are worse. Several keep dashboards in code and
	work well with agents; they answer a different question.
</p>
<div class="panel table-wrap">
	<table>
		<thead><tr><th>Tool</th><th>Runtime model</th><th>Good fit</th></tr></thead>
		<tbody>
			{#each OTHERS as o (o.name)}
				<tr id="alt-{o.key}"><th scope="row"><span class="tool-name"><Logo key={o.key} />{o.name}</span></th><td>{o.model}</td><td>{o.fit}</td></tr>
			{/each}
		</tbody>
	</table>
</div>

<h2>Tier list</h2>
<p>
	Two checks decide the bands: <strong>BI as code</strong> (dashboards are code in Git) and <strong>Static BI</strong> (static
	files at browse time). The four static tools have both and are ranked S to B by their <a href="#scorecard">scorecard</a>
	totals (out of {MAX}). The alternatives are listed for comparison, unscored: C for those that are code but need a server, D
	for those built in a UI. A lower tier here means a different paradigm, not a worse tool.
</p>
<TierList />

<h2>Method and caveats</h2>
<ul class="caveats">
	<li>
		The author built all four versions, and this site itself is the static HTML one: read the scores as an informed opinion for
		one use case, and check them against the live demos and the code.
	</li>
	<li>
		Load numbers are one visit each from one network; marimo's and Observable's depend on CDNs. Lines of code count the page's
		own files, not shared components (the static HTML app's <code>src/lib</code> is about 1,800 lines, reused by every page).
	</li>
	<li>
		Static means the data is as fresh as the last build, and access control is the host's job (for example an authenticated
		proxy in front of the files).
	</li>
</ul>

<style>
	.lede {
		font-size: 1.05rem;
		max-width: 48rem;
	}
	.callout {
		margin: 1.25rem 0;
		padding: 0.9rem 1.1rem;
		border: 1px solid var(--border);
		border-left: 3px solid var(--accent);
		border-radius: 8px;
		background: var(--surface);
		max-width: 48rem;
	}
	.callout strong {
		display: block;
		margin-bottom: 0.25rem;
	}
	.rules li,
	.caveats li {
		margin-bottom: 0.4rem;
		max-width: 48rem;
	}
	.table-wrap {
		overflow-x: auto;
		padding: 0;
	}
	table {
		width: 100%;
		min-width: 44rem; /* narrow screens scroll the panel sideways rather than squeeze the text */
		border-collapse: collapse;
		font-size: 0.9rem;
	}
	th,
	td {
		text-align: left;
		vertical-align: top;
		padding: 0.6rem 0.8rem;
		border-bottom: 1px solid var(--border);
	}
	thead th {
		color: var(--muted);
		font-weight: 600;
		font-size: 0.8rem;
	}
	tbody tr:last-child > * {
		border-bottom: none;
	}
	tbody th {
		font-weight: 600;
		min-width: 9rem;
	}
	.num {
		text-align: right;
		font-variant-numeric: tabular-nums;
		white-space: nowrap;
	}
	.version,
	.question {
		display: block;
		font-weight: 400;
		color: var(--muted);
		font-size: 0.8rem;
		margin-top: 0.15rem;
	}
	.nowrap-ish {
		min-width: 9rem;
	}
	.links {
		display: flex;
		flex-wrap: wrap;
		gap: 0.3rem 1rem;
	}
	td.links {
		flex-direction: column;
		white-space: nowrap;
	}
	.pair {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(20rem, 1fr));
		gap: 0 1rem;
	}
	.tool-name {
		display: flex;
		align-items: center;
		gap: 0.5rem;
	}
	.chart-title {
		margin: 0 0 0.5rem;
		font-size: 0.95rem;
		font-weight: 600;
	}
	.scorecard td {
		min-width: 11rem;
	}
	.why {
		display: block;
		margin-top: 0.3rem;
		color: var(--muted);
		font-size: 0.82rem;
		line-height: 1.4;
	}
	.dots {
		display: inline-flex;
		gap: 3px;
	}
	.dots span {
		width: 10px;
		height: 10px;
		border-radius: 50%;
		border: 1.5px solid var(--muted);
	}
	.dots span.on {
		background: var(--accent);
		border-color: var(--accent);
	}
	.total td,
	.total th {
		font-variant-numeric: tabular-nums;
	}
	tr[id] {
		scroll-margin-top: 4.5rem;
	}
	h3 {
		margin: 2rem 0 0.25rem;
		font-size: 1.1rem;
	}
	.score {
		margin-left: 0.4rem;
		padding: 0.05rem 0.5rem;
		border: 1px solid var(--border);
		border-radius: 999px;
		font-size: 0.85rem;
		font-weight: 600;
		color: var(--muted);
		font-variant-numeric: tabular-nums;
	}
	.verdict {
		margin-top: 0;
		font-style: italic;
		color: var(--muted);
	}
	code {
		font-size: 0.85em;
	}
</style>
