// The page's data: the JSON dagster/data_lab_dagster/observability.py exports from the Dagster
// definitions and instance (`npm run observability` at the repo root), published to R2 like the other
// pages' data. The dbt models' SQL (sql.json) is fetched in the browser, when a model's details open.
import { tables } from '#lib/data.js';

export const _DIR = 'data-observability';

export async function load({ fetch }) {
	return tables(fetch, _DIR, ['assets', 'groups', 'checks', 'runs', 'meta']);
}
