// The comparison's content: the four builds of the Electricity transition dashboard, their scores
// per criterion, and the load measurements. +page.svelte only lays it out.
//
// Load measurements: one cold-cache visit per page with Playwright's headless Chromium (1280x900)
// on 2026-12-01, counting every response the page and its workers received (body bytes as
// transferred, i.e. compressed) until its charts were drawn. Time to first chart is from navigation
// until the first chart canvas/SVG appeared. Repeat these after a tool upgrade or a rebuild.
import { REPO } from '#lib/cards.js';

const SITE = 'https://lab.stefanzhelev.com';

/**
 * @typedef {{
 *   key: string, name: string, version: string, how: string,
 *   demo: string, code: {label: string, href: string}[], lines: string,
 *   mb: number, requests: number, firstChart: number, loads: string,
 *   verdict: string, strength: string, tradeoff: string, when: string
 * }} Tool
 */

/** @type {Tool[]} In ranking order (the scorecard's totals); Evidence before Observable on a tie, for its polish. */
export const TOOLS = [
	{
		key: 'html',
		name: 'Static HTML',
		version: 'SvelteKit 3 + ECharts 6, data by DuckDB at build',
		how: 'SQL files run by DuckDB at build time write small JSON files; Svelte pages draw them with ECharts.',
		demo: `${SITE}/energy/electricity-transition/`,
		code: [
			{ label: 'Page', href: `${REPO}/tree/main/bi/static-html/src/routes/energy/electricity-transition` },
			{ label: 'SQL', href: `${REPO}/tree/main/bi/static-html/sources/energy` }
		],
		lines: '248 Svelte/JS + 90 SQL, plus shared components',
		mb: 0.31,
		requests: 22,
		firstChart: 0.4,
		loads: 'Prerendered HTML, the ECharts bundle and ~20 KB of JSON. Each country in the picker is a ~1 KB file.',
		verdict: 'The lightest and most portable result, at the price of owning every component.',
		strength:
			'Nothing framework-specific between the SQL and the chart: plain Svelte, SQL and ECharts options, which models know well and svelte-check and the build verify. The viewer downloads a third of a megabyte and sees charts in under half a second; the site is a folder any host can serve.',
		tradeoff:
			'You build what the frameworks give you for free: tiles, tables, dropdowns, export buttons. Interactivity is limited to what was precomputed, so a new filter means a new query and a rebuild, and combinations multiply files.',
		when: 'Public data stories, reports embedded in a product or docs site, and dashboards with many viewers and a known set of questions.'
	},
	{
		key: 'evidence',
		name: 'Evidence',
		version: 'open source, v40, DuckDB-WASM in the browser',
		how: 'Markdown pages with SQL blocks and chart components; sources are queried at build and shipped as Parquet.',
		demo: `${SITE}/evidence/energy/electricity-transition/`,
		code: [
			{ label: 'Page', href: `${REPO}/blob/main/bi/evidence/pages/energy/electricity-transition/index.md` },
			{ label: 'Source', href: `${REPO}/tree/main/bi/evidence/sources/energy` }
		],
		lines: '172 Markdown/SQL',
		mb: 12.93,
		requests: 91,
		firstChart: 1.1,
		loads:
			'Prerendered charts first, then a 2.7 MB app bundle, DuckDB-WASM (7.2 MB) and Parquet for the inputs, including tables of sources this page does not use.',
		verdict: 'The fastest way for a SQL analyst to ship a polished report.',
		strength:
			'The shortest page of the four: a SQL block and a component per chart, with tiles, tables, dropdowns and formatting built in. Query results are baked into the prerendered page, so charts show quickly even though the bundle is large.',
		tradeoff:
			'The heaviest download for a static page, and the build is large enough that DuckDB-WASM must be hosted outside Cloudflare Pages. Going beyond a component’s props means writing Svelte inside the framework.',
		when: 'Analysts who own recurring reporting in SQL and want pages without front-end work.'
	},
	{
		key: 'observable',
		name: 'Observable Framework',
		version: 'v1.13, DuckDB-WASM in the browser',
		how: 'Markdown pages with SQL and JavaScript cells; data loaders (any language) run at build time and write Parquet.',
		demo: `${SITE}/observable/energy/electricity-transition`,
		code: [
			{ label: 'Page', href: `${REPO}/blob/main/bi/observable/src/energy/electricity-transition.md` },
			{ label: 'Loader', href: `${REPO}/blob/main/bi/observable/src/data/owid_energy.parquet.py` }
		],
		lines: '205 Markdown/SQL/JS + a 5-line loader',
		mb: 8.22,
		requests: 55,
		firstChart: 2.1,
		loads: 'DuckDB-WASM (6.6 MB) and its Parquet extension, then the 0.4 MB Parquet file; the charts wait for the queries.',
		verdict: 'The most expressive of the four, for people who think in JavaScript.',
		strength:
			'Reactive cells, Observable Plot and D3 make any interaction possible, and SQL runs in the browser over a Parquet file the build produced. Data loaders in Python, SQL or shell keep the data step in the same repo, cached between builds.',
		tradeoff:
			'Every visitor downloads DuckDB-WASM before the first chart. Reactivity is implicit across cells, so an agent needs the preview to see what a change broke, and polish (number tiles, tables) is hand-written.',
		when: 'Custom visual analysis, data journalism and interactive explainers where the interaction is the point.'
	},
	{
		key: 'marimo',
		name: 'marimo',
		version: 'WASM export (Pyodide), via barnacles',
		how: 'A Python notebook stored as a .py file; exported to HTML that runs Python in the browser with Pyodide.',
		demo: `${SITE}/marimo/notebooks/energy/electricity-transition/`,
		code: [{ label: 'Notebook', href: `${REPO}/blob/main/bi/marimo/notebooks/energy/electricity_transition.py` }],
		lines: '353 Python',
		mb: 34.42,
		requests: 301,
		firstChart: 18.8,
		loads:
			'Pyodide, then DuckDB, pandas, numpy and marimo wheels from jsDelivr and PyPI, then the CSV from GitHub; only then does Python run the notebook.',
		verdict: 'Real Python in the browser, paid for in load time.',
		strength:
			'The same .py file is the notebook, a script and the app; cells declare their inputs and outputs, so the dependency graph is in the file and `marimo check` lints it. Viewers get full interactivity: a dropdown re-runs the Python that depends on it.',
		tradeoff:
			'34 MB and about 19 seconds before the first chart, and the page depends on third-party CDNs at browse time. Exporting in html mode instead gives a light, static snapshot, but without interactivity.',
		when: 'Python teams sharing analysis, models and what-if tools, where viewers expect to wait for something that computes.'
	}
];

/** @typedef {{key: string, name: string, question: string, scores: Record<string, [number, string]>}} Criterion */

/** @type {Criterion[]} The criteria, in the scorecard's order. Scores are 1 to 5 for each tool, by TOOLS key. */
export const CRITERIA = [
	{
		key: 'build',
		name: 'Build workflow',
		question: 'How many steps from a change to the files you deploy, and how much of it you write yourself?',
		scores: {
			html: [3, 'Two steps, `npm run sources` then `vite build`. You write the components: a chart is ECharts options.'],
			evidence: [4, 'Two steps, `npm run sources` then build. Markdown pages; the components come with the framework.'],
			observable: [4, 'One build; data loaders run inside it and are cached. Markdown with SQL and JS cells.'],
			marimo: [4, 'One .py file; one export command. Runs as a notebook in the editor while you work.']
		}
	},
	{
		key: 'agents',
		name: 'Agent-assisted editing',
		question: 'Can an agent make a change and verify it from a terminal, without a UI?',
		scores: {
			html: [5, 'Plain Svelte, SQL and ECharts; svelte-check and the build catch mistakes, and a screenshot shows the rest.'],
			evidence: [4, 'Very little to write, but component props are Evidence’s own vocabulary; errors show at build or in the browser.'],
			observable: [4, 'Well-known SQL, Plot and JS; implicit reactivity means the agent needs the preview to see what broke.'],
			marimo: [4, 'Pure Python with `marimo check`; explicit cell inputs and outputs make changes easy to reason about.']
		}
	},
	{
		key: 'git',
		name: 'Git reviewability',
		question: 'Does a pull request show what changed, in a form a reviewer can read?',
		scores: {
			html: [4, 'A change spans the .sql, its committed JSON and the page; the JSON diff shows exactly which numbers moved.'],
			evidence: [5, 'One Markdown file per page, with the SQL beside the chart that draws it.'],
			observable: [5, 'One Markdown file per page; data loaders are small scripts beside it.'],
			marimo: [4, 'A plain .py file that diffs well, with some boilerplate per cell (decorators, returned names).']
		}
	},
	{
		key: 'deploy',
		name: 'Deployment',
		question: 'What does it take to host, and what does a visitor depend on?',
		scores: {
			html: [5, '3.7 MB of files for the whole site (both dashboards). Any static host; no third parties at browse time.'],
			evidence: [3, '91 MB build; the DuckDB-WASM file is over Cloudflare Pages’ 25 MiB file limit, so it is served from R2.'],
			observable: [3, '14 MB build; DuckDB-WASM is served from R2 for the same reason.'],
			marimo: [3, '47 MB build, and at browse time the page also needs jsDelivr, PyPI and GitHub (for the CSV).']
		}
	},
	{
		key: 'interactivity',
		name: 'Browser interactivity',
		question: 'What can a viewer change without a rebuild?',
		scores: {
			html: [3, 'Only what was precomputed: the country picker fetches one of 200+ prebuilt files.'],
			evidence: [4, 'Inputs (dropdowns, button groups) re-run SQL in DuckDB-WASM.'],
			observable: [5, 'Anything reactive JS and SQL can do: inputs, cross-filtering, custom D3.'],
			marimo: [5, 'Full Python: a UI element re-runs every cell that depends on it.']
		}
	},
	{
		key: 'polish',
		name: 'Dashboard polish',
		question: 'How finished does it look and feel out of the box: loading states, per-chart export, tiles, layout?',
		scores: {
			html: [5, 'No ceiling: any look or behaviour is possible. Here, export buttons on hover, KPI tiles and a gallery, built by hand; charts draw at once.'],
			evidence: [5, 'Loading animations, download-data and save-image on every chart, KPI tiles and tables: it feels like a dashboard.'],
			observable: [4, 'Clean themes, cards and grids out of the box; per-chart export and loading states are yours to build.'],
			marimo: [3, 'A notebook rendered as an app: tidy, but the layout and look are limited to marimo\u2019s components.']
		}
	},
	{
		key: 'load',
		name: 'Load behaviour',
		question: 'What a first visit downloads, and how long until the first chart (measured below)?',
		scores: {
			html: [5, '0.3 MB in 22 requests; first chart at 0.4 s.'],
			evidence: [3, '12.9 MB in 91 requests; prerendered charts at 1.1 s, interactivity after DuckDB loads.'],
			observable: [3, '8.2 MB in 55 requests; first chart at 2.1 s.'],
			marimo: [1, '34.4 MB in 301 requests; first chart at 18.8 s.']
		}
	}
];

/** A tool's total over all criteria (out of 5 × the number of criteria). @param {string} key */
export const total = (key) =>
	CRITERIA.reduce((sum, c) => sum + c.scores[key][0], 0);

export const MAX = CRITERIA.length * 5;

/** A tool's place in the ranking: tied totals share a place (1 + the number of tools with more). @param {string} key */
export const rank = (key) => 1 + TOOLS.filter((t) => total(t.key) > total(key)).length;

/** The measurements as tables, for the charts and their CSV downloads. */
export const transfer = {
	columns: ['tool', 'mb', 'requests'],
	rows: TOOLS.map((t) => [t.name, t.mb, t.requests])
};
export const firstChart = {
	columns: ['tool', 'seconds'],
	rows: TOOLS.map((t) => [t.name, t.firstChart])
};

/**
 * Popular alternatives that need a server at browse time. `code`: dashboards (or the models and
 * apps behind them) are code in your Git repo, rather than built in a UI and stored in the tool.
 * `key` is their logo in STACK (src/lib/stack.js) and their row's anchor (#alt-<key>).
 */
export const OTHERS = [
	{
		key: 'evidence',
		code: true,
		name: 'Evidence Core',
		model: 'Markdown and SQL like open-source Evidence, but pages are served by Evidence’s runtime rather than exported as files you host.',
		fit: 'Teams that want Evidence’s authoring with managed hosting, scheduling and access control.'
	},
	{
		key: 'lightdash',
		code: true,
		name: 'Lightdash',
		model: 'Metrics defined in dbt YAML, in Git; a server queries the warehouse on every view.',
		fit: 'dbt shops that want governed metrics and self-service exploration.'
	},
	{
		key: 'looker',
		code: true,
		name: 'Looker',
		model: 'LookML models in Git; Google-hosted servers query the warehouse.',
		fit: 'Large organisations with a central semantic layer and a budget.'
	},
	{
		key: 'metabase',
		code: false,
		name: 'Metabase',
		model: 'Questions and dashboards built in a UI and stored in the app’s database; a server and a database to run.',
		fit: 'Business users asking new questions every day, with row-level permissions.'
	},
	{
		key: 'superset',
		code: false,
		name: 'Apache Superset',
		model: 'Charts and dashboards built in a UI over SQL datasets; a server, a metadata database and usually a cache.',
		fit: 'Self-hosted exploration at scale, by teams comfortable running it.'
	},
	{
		key: 'hex',
		code: false,
		name: 'Hex',
		model: 'SQL and Python notebooks in a hosted workspace; compute runs on Hex’s servers.',
		fit: 'Data teams that share analysis and apps with stakeholders.'
	},
	{
		key: 'streamlit',
		code: true,
		name: 'Streamlit',
		model: 'Python apps in Git, but each one is a running Python process on a server.',
		fit: 'Interactive tools that need real compute or live data behind them.'
	},
	{
		key: 'dash',
		code: true,
		name: 'Dash',
		model: 'Plotly’s Python app framework: code in Git, callbacks run on a Python server.',
		fit: 'Production analytical apps with complex callbacks, built by Python teams.'
	}
];

/**
 * The tier list's tiers, best first, with the two checks shown beside each: BI as code (dashboards
 * are code in Git) and Static BI (static files at browse time). S to B hold the four static tools,
 * both checks, by their total (out of MAX): a tool lands in the first tier whose `min` it reaches.
 * C holds the alternatives that are code but need a server, D those that are neither; both unscored.
 * Every tier is drawn, empty or not, so the whole scale stays visible.
 */
export const TIERS = [
	{ tier: 'S', min: 29, code: true, static: true },
	{ tier: 'A', min: 27, code: true, static: true },
	{ tier: 'B', min: 0, code: true, static: true },
	{ tier: 'C', min: null, code: true, static: false },
	{ tier: 'D', min: null, code: false, static: false }
];

/**
 * @typedef {{key: string, name: string, href: string, title: string}} TierItem
 * @typedef {{tier: string, code: boolean, static: boolean, items: TierItem[]}} TierRow
 */

/** @returns {TierRow[]} The tiers with their tools, in ranking order. */
export function tiers() {
	return TIERS.map((t, i) => {
		const row = { tier: t.tier, code: t.code, static: t.static };
		if (t.min === null)
			return {
				...row,
				items: OTHERS.filter((o) => o.code === t.code).map((o) => ({
					key: o.key,
					name: o.name,
					href: `#alt-${o.key}`,
					title: o.model
				}))
			};
		const upper = i === 0 ? MAX + 1 : /** @type {number} */ (TIERS[i - 1].min);
		const min = t.min;
		return {
			...row,
			items: TOOLS.filter((tool) => total(tool.key) >= min && total(tool.key) < upper).map((tool) => ({
				key: tool.key,
				name: tool.name,
				href: `#rank-${tool.key}`,
				title: tool.verdict
			}))
		};
	});
}
