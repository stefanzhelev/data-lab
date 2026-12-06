// While developing, the load functions' fetches of /lab-data/ get the local page data when there is
// some, else R2's (scripts/lab-data.mjs); a build fetches R2 directly (src/lib/data.js).
import { dev } from '$app/env';
import { labData } from '../scripts/lab-data.mjs';

/** @type {import('@sveltejs/kit/hooks').HandleFetch} */
export async function handleFetch({ request, fetch }) {
	const url = new URL(request.url);
	if (dev && url.pathname.startsWith('/lab-data/')) return labData(url.pathname.slice('/lab-data/'.length));
	return fetch(request);
}
