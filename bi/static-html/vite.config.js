import adapter from '@sveltejs/adapter-static';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';
import { labData } from './scripts/lab-data.mjs';

/** `npm run dev` serves /lab-data/: the local page data in .data/ if any, else R2's (scripts/lab-data.mjs). */
const localLabData = {
	name: 'local-lab-data',
	/** @param {import('vite').ViteDevServer} server */
	configureServer(server) {
		server.middlewares.use('/lab-data/', async (req, res) => {
			const response = await labData((req.url ?? '/').split('?')[0].slice(1));
			res.statusCode = response.status;
			response.headers.forEach((value, key) => res.setHeader(key, value));
			res.end(Buffer.from(await response.arrayBuffer()));
		});
	}
};

export default defineConfig({
	plugins: [
		localLabData,
		sveltekit({
			compilerOptions: {
				// Force runes mode for the project, except for libraries. Can be removed in svelte 6.
				runes: ({ filename }) =>
					filename.split(/[/\\]/).includes('node_modules') ? undefined : true
			},
			// A static site, like the Evidence build: every page is prerendered (src/routes/+layout.js)
			// into build/, with the data it loads from R2 (src/lib/data.js) inlined. No server at runtime.
			adapter: adapter({ fallback: '404.html' }),
			// Prerendering fetches the data cross-origin as the site would, so R2's CORS policy
			// (infra/cloudflare.tf) allows it; the default origin, http://sveltekit-prerender, isn't.
			paths: { origin: 'https://stefanzhelev.com' },
			prerender: {
				// With that origin, links to the other BI tools' folders count as this site's, but their
				// pages are in their own Pages projects (functions/_middleware.js): don't crawl them.
				handleHttpError: ({ path, message }) => {
					if (/^\/(evidence|marimo|observable)(\/|$)/.test(path)) return;
					throw new Error(message);
				}
			}
		})
	],
	// ECharts is most of the dashboard's JavaScript (~600 kB, ~200 kB gzipped), even with only the
	// charts it uses (src/lib/echarts.js).
	build: { chunkSizeWarningLimit: 1000 }
});
