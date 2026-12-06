// The EU energy report's data: the JSON that `npm run sources` wrote (and publish_data.py put in R2) from
// sources/eurostat/energy/eurostat/<section>/, one folder per section. Split queries (a dropdown or
// buttons) load their index and the default selection's file; the sections fetch other selections.
import { split, table, tables } from '#lib/data.js';

export const _DIR = 'eurostat/energy/eurostat';

/** The default selection of every split query, by section and query. */
export const _DEFAULTS = {
	balances: { mix: { country: 'Poland' } },
	renewables: { compare: { country: 'Sweden' } },
	efficiency: { intensity_compare: { country: 'Bulgaria' } },
	imports: { oil_origin: { country: 'Germany' } },
	electricity: { mix: { country: 'Germany' } },
	'final-use': { mix: { country: 'EU-27', sector: 'All sectors' } },
	'power-prices': { latest: { currency: 'EUR' } },
	'gas-prices': { latest: { currency: 'EUR' } }
};

/** The plain (not split) results of every section. */
const SECTIONS = {
	balances: ['kpi', 'supply', 'sectors', 'fossil'],
	renewables: ['kpi', 'eu', 'latest'],
	efficiency: ['kpi', 'eu', 'intensity'],
	imports: ['kpi', 'eu', 'latest'],
	oil: ['products', 'crude', 'stocks'],
	gas: ['kpi', 'eu', 'season', 'origin'],
	electricity: ['kpi', 'generation', 'capacity', 'batteries'],
	'renewables-waste': ['kpi', 'capacity', 'by_country', 'bio', 'solar_thermal'],
	coal: ['kpi', 'eu', 'monthly', 'producers'],
	hydrogen: ['kpi', 'routes', 'uses', 'producers'],
	'final-use': ['kpi', 'end_use', 'heating'],
	'power-prices': ['kpi', 'eu', 'components'],
	'gas-prices': ['kpi', 'eu', 'components'],
	'degree-days': ['kpi', 'eu', 'months', 'change']
};

export async function load({ fetch }) {
	const sections = await Promise.all(
		Object.entries(SECTIONS).map(async ([section, names]) => {
			const splits = Object.entries(/** @type {Record<string, Record<string, Record<string, string>>>} */ (_DEFAULTS)[section] ?? {});
			const [plain, ...loaded] = await Promise.all([
				tables(fetch, `${_DIR}/${section}`, names),
				...splits.map(([name, selection]) => split(fetch, `${_DIR}/${section}/${name}`, selection))
			]);
			return [section, { ...plain, ...Object.fromEntries(splits.map(([name], i) => [name, loaded[i]])) }];
		})
	);
	return { sections: Object.fromEntries(sections), datasets: await table(fetch, `${_DIR}/datasets`) };
}
