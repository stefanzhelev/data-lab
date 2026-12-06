// The page data under lab-data/ while developing: the file `npm run sources` (or, for the Data
// Observability page, `npm run observability`) wrote to .data/ when there is one, else the published
// one in R2. So `npm run dev` shows what you just exported without publishing it first, and every other
// page still has its data. The dev server serves /lab-data/ with it (vite.config.js) and the load
// functions' fetches get it there (src/hooks.server.js); a build always reads R2 (src/lib/data.js).
import { readFile } from 'node:fs/promises';
import { dirname, join, normalize, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

export const R2_DATA_URL = 'https://data.stefanzhelev.com/lab-data';
const DATA = join(dirname(fileURLToPath(import.meta.url)), '..', '.data');

/**
 * One file under lab-data/, by its path there (e.g. "energy/electricity-transition/kpi.json"), as a
 * Response: local when .data/ has it, otherwise fetched from R2 (its 404 if R2 hasn't it either).
 * @param {string} path
 * @returns {Promise<Response>}
 */
export async function labData(path) {
	const file = normalize(join(DATA, decodeURIComponent(path)));
	if (file.startsWith(DATA + sep)) {
		try {
			const body = await readFile(file);
			return new Response(body, { headers: { 'content-type': 'application/json', 'x-lab-data': 'local' } });
		} catch {
			// not exported locally: the published copy
		}
	}
	const remote = await fetch(`${R2_DATA_URL}/${path}`);
	return new Response(remote.body, {
		status: remote.status,
		headers: { 'content-type': remote.headers.get('content-type') ?? 'application/json', 'x-lab-data': 'r2' }
	});
}
