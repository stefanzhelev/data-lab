// The page's data: the JSON dagster/data_lab_dagster/observability.py exports from the Dagster
// definitions and instance (`npm run observability` at the repo root), published to R2 like the other
// pages' data. The dbt catalog (catalog.json) is every model, source, test and macro of the dbt project;
// the SQL (sql.json) is fetched in the browser, the first time any is asked for (sql.js).
import { tables } from '#lib/data.js';

export const _DIR = 'data-observability';

export async function load({ fetch }) {
	return tables(fetch, _DIR, ['assets', 'groups', 'checks', 'runs', 'meta', 'catalog']);
}
