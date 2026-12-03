// The page's data: the JSON that `npm run sources` wrote from sources/eurostat-ai-adoption/,
// which reads the dbt marts (dbt/models/eurostat-ai-adoption/) from the Hugging Face S3 bucket.
import { split, tables } from '#lib/data.js';

export const _DIR = 'eurostat-ai-adoption/ai/european-ai-adoption-gap';
export const _DEFAULT_COUNTRY = 'Germany';

export async function load({ fetch }) {
	const [data, trend] = await Promise.all([
		tables(fetch, _DIR, [
			'kpi',
			'countries',
			'eu_by_size',
			'people_vs_firms',
			'people_groups',
			'sectors',
			'technologies',
			'barriers',
			'countries_table'
		]),
		// split by country (the dropdown): one file each
		split(fetch, `${_DIR}/country_trend`, { country: _DEFAULT_COUNTRY })
	]);
	return { ...data, trend };
}
