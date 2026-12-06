// Reading the JSON that `npm run sources` writes (scripts/sources.mjs) and scripts/publish_data.py
// publishes to the R2 bucket behind data.stefanzhelev.com, under lab-data/<source>/.
// Every file is a table, {columns: string[], rows: any[][]}.

/**
 * Where the data is: R2 in a build; with `npm run dev`, the dev server's /lab-data/, which serves the
 * local .data/ and falls back to R2 (scripts/lab-data.mjs). VITE_DATA_URL overrides both (e.g. for a
 * bucket of test data).
 */
const DATA_URL = import.meta.env.VITE_DATA_URL || (import.meta.env.DEV ? '/lab-data' : 'https://data.stefanzhelev.com/lab-data');

/**
 * @typedef {{columns: string[], rows: any[][]}} Table
 */

/**
 * Fetch one result by its path under lab-data/, without .json, e.g.
 * table(fetch, 'energy/electricity-transition/kpi'). Pass the `fetch` from a load function
 * (so prerendering inlines it) or the global one in the browser.
 * @param {typeof fetch} fetch
 * @param {string} path
 * @returns {Promise<Table>}
 */
export async function table(fetch, path) {
	const url = `${DATA_URL}/${path}.json`;
	const res = await fetch(url);
	if (!res.ok) throw new Error(`${url}: ${res.status} (not published? scripts/publish_data.py)`);
	return res.json();
}

/**
 * Several results at once, by name: tables(fetch, 'energy/electricity-transition', ['kpi', 'leaders'])
 * -> {kpi, leaders}.
 * @template {string} K
 * @param {typeof fetch} fetch
 * @param {string} dir
 * @param {K[]} names
 * @returns {Promise<Record<K, Table>>}
 */
export async function tables(fetch, dir, names) {
	const results = await Promise.all(names.map((name) => table(fetch, `${dir}/${name}`)));
	return /** @type {Record<K, Table>} */ (Object.fromEntries(names.map((name, i) => [name, results[i]])));
}

/**
 * A table as an array of row objects, for components that want {column: value}.
 * @param {Table} t
 * @returns {Record<string, any>[]}
 */
export const objects = (t) => t.rows.map((row) => Object.fromEntries(t.columns.map((c, i) => [c, row[i]])));

/**
 * A long table (one row per x and series) as a wide one (one column per series), in the order the
 * series first appear: pivot(t, 'year', 'origin', 'share').
 * @param {Table} t
 * @param {string} x
 * @param {string} series
 * @param {string} value
 * @returns {Table}
 */
export function pivot(t, x, series, value) {
	const [xi, si, vi] = [x, series, value].map((c) => t.columns.indexOf(c));
	const names = [...new Set(t.rows.map((r) => r[si]))];
	const byX = new Map();
	for (const r of t.rows) {
		if (!byX.has(r[xi])) byX.set(r[xi], [r[xi], ...names.map(() => null)]);
		byX.get(r[xi])[1 + names.indexOf(r[si])] = r[vi];
	}
	return { columns: [x, ...names], rows: [...byX.values()] };
}

// Queries split by a column (`-- split: country` in the SQL): an index of the values and their
// files, {columns: [<column>..., 'file'], rows}, and one file per value. See src/lib/split.svelte.js.

/**
 * The file for a selection, e.g. findFile(index, {country: 'Poland'}) -> 'poland'.
 * @param {Table} index
 * @param {Record<string, any>} selection
 */
export function findFile(index, selection) {
	const keys = index.columns.slice(0, -1);
	return index.rows.find((r) => keys.every((k, i) => r[i] === selection[k]))?.at(-1);
}

/**
 * A split query's index and the file for one selection, for a load function.
 * @param {typeof fetch} fetch
 * @param {string} path the query's path, e.g. 'eurostat/energy/eurostat/balances/mix'
 * @param {Record<string, any>} selection e.g. {country: 'Poland'}
 * @returns {Promise<{index: Table, table: Table, selection: Record<string, any>}>}
 */
export async function split(fetch, path, selection) {
	const index = await table(fetch, `${path}/index`);
	const file = findFile(index, selection);
	if (!file) throw new Error(`${path}: nothing for ${JSON.stringify(selection)}`);
	return { index, table: await table(fetch, `${path}/${file}`), selection };
}

/**
 * The values of one split column, in index order, e.g. the countries for a dropdown.
 * @param {Table} index
 * @param {string} column
 * @returns {any[]}
 */
export const options = (index, column) => [...new Set(index.rows.map((r) => r[index.columns.indexOf(column)]))];
