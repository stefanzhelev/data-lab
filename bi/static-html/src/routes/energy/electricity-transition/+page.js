// The page's data: the JSON that `npm run sources` wrote (and publish_data.py put in R2) from sources/energy/electricity-transition/.
// (Kit only allows its own exports here, and ones starting with _.)
// Fetched at build time (prerendering inlines it into the page) and on client-side navigation.
import { table, tables } from '#lib/data.js';

export const _DIR = 'energy/electricity-transition';
export const _DEFAULT_COUNTRY = 'United Kingdom';

export async function load({ fetch }) {
	const [data, countries] = await Promise.all([
		tables(fetch, _DIR, ['kpi', 'world_by_source', 'leaders', 'wealth', 'decades', 'latest_table']),
		// mix.sql is split by country: an index of the countries, and one file per country
		table(fetch, `${_DIR}/mix/index`)
	]);
	const file = countries.rows.find(([name]) => name === _DEFAULT_COUNTRY)?.[1];
	const mix = await table(fetch, `${_DIR}/mix/${file}`);
	return { ...data, countries, mix };
}
