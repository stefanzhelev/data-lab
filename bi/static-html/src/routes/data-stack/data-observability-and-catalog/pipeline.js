// A dashboard's own slice of the Data Observability export: the Dagster group(s) its charts come from
// (a card's `groups`, src/lib/cards.js). Loaded at build time by src/routes/+layout.server.js, so only
// the slice, not the whole export, is inlined into each page. The two lines under a dashboard's title
// (PageMeta.svelte) show its summary; PipelineSections.svelte, at the bottom of the page, the rest.
import { objects, tables } from '#lib/data.js';
import { _DIR } from './+page.js';

/**
 * @typedef {{
 *   groups: string[],
 *   assets: number,
 *   materialized_at: string | null,
 *   run_at: string | null,
 *   run_status: string | null,
 *   checks_passed: number,
 *   checks_total: number,
 *   source: number,
 *   model: number,
 *   test: number,
 *   macro: number
 * }} Summary
 * @typedef {import('#lib/data.js').Table} Table
 * @typedef {{summary: Summary, detail: {groups: Table, assets: Table, checks: Table, catalog: Table} | null}} Pipeline
 */

/** Keep the rows of a table whose `column` passes `keep`. @param {Table} t @param {string} column @param {(v: any) => boolean} keep */
const where = (t, column, keep) => {
	const i = t.columns.indexOf(column);
	return { columns: t.columns, rows: t.rows.filter((r) => keep(r[i])) };
};

/**
 * The summary of some groups (summed, with the latest run), and for a dashboard their assets, checks
 * and catalog entries. 'all' is the Data Observability page itself: every group, the summary only (the
 * page has the rest).
 * @param {typeof fetch} fetch
 * @param {string[] | 'all'} wanted
 * @returns {Promise<Pipeline>}
 */
export async function pipeline(fetch, wanted) {
	const data = await tables(fetch, _DIR, ['groups', 'assets', 'checks', 'catalog']);
	const all = wanted === 'all';
	const inGroups = (/** @type {string} */ g) => all || wanted.includes(g);
	const groups = where(data.groups, 'group', inGroups);
	const assets = where(data.assets, 'group', inGroups);
	const ids = new Set(objects(assets).map((a) => a.id));
	const checks = where(data.checks, 'asset', (id) => ids.has(id));
	// on a dashboard, its groups' entries (not the shared macros); on the Data Observability page, every one
	const catalog = all ? data.catalog : where(data.catalog, 'group', inGroups);

	const groupRows = objects(groups);
	const latest = groupRows.filter((g) => g.run_at).sort((a, b) => (a.run_at < b.run_at ? -1 : 1)).at(-1);
	const checkRows = objects(checks);
	/** @type {Record<string, number>} */
	const types = { source: 0, model: 0, test: 0, macro: 0 };
	for (const e of objects(catalog)) types[e.type] = (types[e.type] ?? 0) + 1;
	// the latest run of each group: a failure anywhere shows
	const failed = groupRows.find((g) => g.run_status && g.run_status !== 'success');

	return {
		summary: {
			groups: groupRows.map((g) => g.title),
			assets: assets.rows.length,
			// the latest materialization of any of the groups' assets
			materialized_at:
				objects(assets)
					.map((a) => a.materialized_at)
					.filter(Boolean)
					.sort()
					.at(-1) ?? null,
			run_at: latest?.run_at ?? null,
			run_status: failed?.run_status ?? latest?.run_status ?? null,
			checks_passed: checkRows.filter((c) => c.status === 'passed').length,
			checks_total: checkRows.length,
			source: types.source,
			model: types.model,
			test: types.test,
			macro: types.macro
		},
		detail: all ? null : { groups, assets, checks, catalog }
	};
}
