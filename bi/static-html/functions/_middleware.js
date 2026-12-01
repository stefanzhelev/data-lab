// Cloudflare Pages Function of the site's root project (stefanzhelev-datalab, this static HTML
// app): forwards each BI tool's folder of lab.stefanzhelev.com to the tool's own Pages project,
// so every tool deploys on its own (bi/deploy.py <tool>). The tools' projects hold their sites under
// the same folder (evidence/…), so the path is passed on as it is.
//
// It runs only for these folders: static/_routes.json lists them; everything else is served as
// static files, without a function call.
//
// The hosts are the projects' pages.dev names (infra/cloudflare.tf). pages.dev names are global, so a
// project can get a suffix: check them against `tofu output tool_pages_dev` after creating them.
const TOOLS = {
	evidence: 'stefanzhelev-datalab-evidence.pages.dev',
	marimo: 'stefanzhelev-datalab-marimo.pages.dev',
	observable: 'stefanzhelev-datalab-observable.pages.dev'
};

/** @param {{request: Request, next: () => Promise<Response>}} context */
export async function onRequest({ request, next }) {
	const url = new URL(request.url);
	const host = TOOLS[/** @type {keyof typeof TOOLS} */ (url.pathname.split('/')[1])];
	if (!host) return next();

	const upstream = new URL(url.pathname + url.search, `https://${host}`);
	const response = await fetch(new Request(upstream, request), { redirect: 'manual' });

	// The tools' own redirects (e.g. /evidence -> /evidence/) point at their pages.dev host: keep
	// visitors on lab.stefanzhelev.com.
	const location = response.headers.get('location');
	if (!location) return response;
	const target = new URL(location, upstream);
	if (target.host !== host) return response;
	const headers = new Headers(response.headers);
	headers.set('location', target.pathname + target.search + target.hash);
	return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
}
