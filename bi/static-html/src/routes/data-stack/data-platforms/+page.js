// The page's data: the JSON that `npm run sources -- data-platforms` wrote from the benchmark's run records
// (sources/data-platforms/) and publish_data.py put in R2. Fetched at build time (prerendering inlines it).
import { tables } from '#lib/data.js';

export const _DIR = 'data-platforms';

export async function load({ fetch }) {
	return tables(fetch, _DIR, ['dbt_time', 'steps', 'results', 'findings', 'sizes', 'scale', 'parity', 'kept', 'reads', 'snowflake', 'catalog']);
}
