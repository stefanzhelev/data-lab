// The tools a page is built with, by key: a card's `stack` (src/lib/cards.js) lists these keys.
// Shown as icons on the gallery cards and as icon + name in the gallery's technology filter, like
// the Evidence site (bi/evidence/components/GalleryCard.svelte). `light` is the icon on the light
// theme, `dark` on the dark one.
//
// The rest are not used by a card at the moment (the filters list only the tools the cards use).
// None of these logos is on assets.stefanzhelev.com yet. In static/logos/: Svelte's official logo
// (from the SvelteKit templates) and Apache ECharts' from Simple Icons (CC0) in its brand red
// #AA344D (https://dashboardicons.com/icons/external/simpleicons/apacheecharts). DuckDB's is drawn as
// in the Evidence site. Swap in assets.stefanzhelev.com URLs when they exist.
import { asset } from '$app/paths';

/** @param {string} svg */
const inline = (svg) => `data:image/svg+xml,${encodeURIComponent(svg)}`;

/** @param {string} ring */
const duckdb = (ring) =>
	inline(
		`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><circle cx="16" cy="16" r="15" fill="#000" stroke="${ring}" stroke-width="2"/>` +
			'<circle cx="13" cy="16" r="7" fill="#fff100"/><rect x="21.5" y="13.5" width="5.5" height="5" rx="2.5" fill="#fff100"/></svg>'
	);

/** @type {Record<string, {name: string, light: string, dark: string}>} */
export const STACK = {
	// The dashboards' card label: a static site. Icon from selfh.st/icons
	// (https://cdn.jsdelivr.net/gh/selfhst/icons/png/html5.png), copied to static/logos/.
	html: { name: 'Static HTML', light: asset('logos/html5.png'), dark: asset('logos/html5.png') },
	sveltekit: { name: 'SvelteKit', light: asset('logos/svelte.svg'), dark: asset('logos/svelte.svg') },
	echarts: { name: 'ECharts', light: asset('logos/echarts.svg'), dark: asset('logos/echarts.svg') },
	duckdb: { name: 'DuckDB', light: duckdb('#000'), dark: duckdb('#9ca3af') },
	// A 128px copy of assets.stefanzhelev.com/logos/dbt/dbt_128x128.png (one logo for both themes).
	dbt: { name: 'dbt', light: asset('logos/dbt.png'), dark: asset('logos/dbt.png') },
	// The orchestrator, and DuckLake (the lakehouse format the data platforms benchmark measures): 128px copies of
	// assets.stefanzhelev.com/logos/<tool>/<tool>_128x128.png (one logo for both themes).
	dagster: { name: 'Dagster', light: asset('logos/dagster.png'), dark: asset('logos/dagster.png') },
	ducklake: { name: 'DuckLake', light: asset('logos/ducklake.png'), dark: asset('logos/ducklake.png') },
	// The coding agent the pages were built with (every card lists it). A 128px copy of
	// assets.stefanzhelev.com/logos/claude-code/claude-code_128x128.png (one logo for both themes).
	'claude-code': { name: 'Claude Code', light: asset('logos/claude-code.png'), dark: asset('logos/claude-code.png') },
	// The platform of the Self-Hosted Data Stack article (infra/flux-apps): 128px copies of
	// assets.stefanzhelev.com/logos/<tool>/<tool>_128x128.png (one logo for both themes).
	kubernetes: { name: 'Kubernetes', light: asset('logos/kubernetes.png'), dark: asset('logos/kubernetes.png') },
	fluxcd: { name: 'FluxCD', light: asset('logos/fluxcd.png'), dark: asset('logos/fluxcd.png') },
	harbor: { name: 'Harbor', light: asset('logos/harbor.png'), dark: asset('logos/harbor.png') },
	forgejo: { name: 'Forgejo', light: asset('logos/forgejo.png'), dark: asset('logos/forgejo.png') },
	authentik: { name: 'Authentik', light: asset('logos/authentik.png'), dark: asset('logos/authentik.png') },
	headscale: { name: 'Headscale', light: asset('logos/headscale.png'), dark: asset('logos/headscale.png') },
	vault: { name: 'Vault', light: asset('logos/vault.png'), dark: asset('logos/vault.png') },
	// The other BI tools of the lab (the Static BI as Code comparison): 128px copies of
	// assets.stefanzhelev.com/logos/<tool>/<tool>[_light]_128x128.png, the ones the Evidence site uses.
	evidence: { name: 'Evidence', light: asset('logos/evidence_light.png'), dark: asset('logos/evidence.png') },
	observable: {
		name: 'Observable Framework',
		light: asset('logos/observable_light.png'),
		dark: asset('logos/observable.png')
	},
	marimo: { name: 'marimo', light: asset('logos/marimo.png'), dark: asset('logos/marimo.png') },
	// Server-backed BI tools, in the comparison's tier list only. Lightdash's logo is from
	// assets.stefanzhelev.com; the rest are Simple Icons (CC0, cdn.simpleicons.org/<slug>, in their
	// brand colours). Dash is Plotly's, so it shows Plotly's logo. Hex has no Simple Icon: it gets a
	// plain monogram, not an imitation of its logo.
	lightdash: { name: 'Lightdash', light: asset('logos/lightdash.png'), dark: asset('logos/lightdash.png') },
	looker: { name: 'Looker', light: asset('logos/looker.svg'), dark: asset('logos/looker.svg') },
	metabase: { name: 'Metabase', light: asset('logos/metabase.svg'), dark: asset('logos/metabase.svg') },
	superset: { name: 'Apache Superset', light: asset('logos/apachesuperset.svg'), dark: asset('logos/apachesuperset.svg') },
	streamlit: { name: 'Streamlit', light: asset('logos/streamlit.svg'), dark: asset('logos/streamlit.svg') },
	dash: { name: 'Dash', light: asset('logos/plotly.svg'), dark: asset('logos/plotly.svg') },
	hex: { name: 'Hex', light: monogram('H', '#666666'), dark: monogram('H', '#9c9c9c') },
	// Data platforms compared in /data-stack/data-platforms/. ClickHouse's is a 128px copy of
	// assets.stefanzhelev.com/logos/clickhouse/clickhouse_128x128.png; Snowflake's is its Simple Icon (CC0)
	// in its brand blue; Iceberg's is the Apache Iceberg mark from homarr-labs/dashboard-icons.
	clickhouse: { name: 'ClickHouse', light: asset('logos/clickhouse.png'), dark: asset('logos/clickhouse.png') },
	iceberg: { name: 'Apache Iceberg', light: asset('logos/iceberg.svg'), dark: asset('logos/iceberg.svg') },
	snowflake: { name: 'Snowflake', light: asset('logos/snowflake.svg'), dark: asset('logos/snowflake.svg') }
};

/** A placeholder icon for a tool without a logo here: its initial in a rounded square. @param {string} letter @param {string} color */
function monogram(letter, color) {
	return inline(
		`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><rect x="1.5" y="1.5" width="29" height="29" rx="7" fill="none" stroke="${color}" stroke-width="2.5"/>` +
			`<text x="16" y="22" text-anchor="middle" font-family="system-ui, sans-serif" font-size="17" font-weight="700" fill="${color}">${letter}</text></svg>`
	);
}

/**
 * The order the main technologies are listed in everywhere: the home page's technology filter, the
 * gallery cards' icons and the line under a page's title. Other tools go between these and Claude Code,
 * in their card order, so Claude Code is always last.
 */
export const FEATURED = ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'];

/** A card's stack keys in FEATURED order, the other tools before Claude Code, keeping their order. @param {string[]} keys */
export function ordered(keys) {
	const last = FEATURED.indexOf('claude-code');
	const rank = (/** @type {string} */ k) => (FEATURED.includes(k) ? FEATURED.indexOf(k) + (k === 'claude-code' ? 1 : 0) : last + 0.5);
	return [...keys].sort((a, b) => rank(a) - rank(b));
}

/** The STACK entry for a key; throws on unknown keys so a typo in cards.js shows up. @param {string} key */
export function tool(key) {
	if (!STACK[key]) throw new Error(`unknown stack "${key}"; known: ${Object.keys(STACK).join(', ')}`);
	return STACK[key];
}
