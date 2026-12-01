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
	duckdb: { name: 'DuckDB', light: duckdb('#000'), dark: duckdb('#9ca3af') }
};

/** The STACK entry for a key; throws on unknown keys so a typo in cards.js shows up. @param {string} key */
export function tool(key) {
	if (!STACK[key]) throw new Error(`unknown stack "${key}"; known: ${Object.keys(STACK).join(', ')}`);
	return STACK[key];
}
