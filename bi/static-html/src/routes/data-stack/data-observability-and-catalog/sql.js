// sql.json, fetched in the browser once, the first time any SQL is asked for: the dbt models' SQL by
// asset id, and the catalog's singular tests' and macros' by catalog id (test:<name>, macro:<name>).
import { table } from '#lib/data.js';
import { _DIR } from './+page.js';

/** @type {Promise<Map<string, string>> | null} */
let files = null;

/** The SQL of an asset or catalog entry, or '' when none was exported. @param {string} id */
export async function sqlOf(id) {
	files ??= table(fetch, `${_DIR}/sql`).then((t) => new Map(t.rows.map((r) => [r[0], r[1]])));
	return (await files).get(id) ?? '';
}
