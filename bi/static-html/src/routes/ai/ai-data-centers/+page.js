// The page's data: the JSON that `npm run sources` wrote from sources/epoch-ai-data-centers/,
// which reads the dbt marts (dbt/models/epoch-ai-data-centers/) from the Hugging Face S3 bucket.
import { split, tables } from '#lib/data.js';

export const _DIR = 'epoch-ai-data-centers/ai/ai-data-centers';
export const _DEFAULT_METRIC = 'IT power (GW)';
export const _DEFAULT_SITE = 'Colossus 2';

export async function load({ fetch }) {
	const [data, byOwner, byCountry, site] = await Promise.all([
		tables(fetch, _DIR, ['kpi', 'countries', 'owners', 'users', 'sites_top', 'chips', 'chip_designers', 'sites_table']),
		// split by measure (the buttons) or site (the dropdown): one file each
		split(fetch, `${_DIR}/buildout_owner`, { metric: _DEFAULT_METRIC }),
		split(fetch, `${_DIR}/buildout_country`, { metric: _DEFAULT_METRIC }),
		split(fetch, `${_DIR}/site_timeline`, { data_center: _DEFAULT_SITE })
	]);
	return { ...data, byOwner, byCountry, site };
}
