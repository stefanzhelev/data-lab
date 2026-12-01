import adapter from '@sveltejs/adapter-static';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

export default defineConfig({
	plugins: [
		sveltekit({
			compilerOptions: {
				// Force runes mode for the project, except for libraries. Can be removed in svelte 6.
				runes: ({ filename }) =>
					filename.split(/[/\\]/).includes('node_modules') ? undefined : true
			},
			// A static site, like the Evidence build: every page is prerendered (src/routes/+layout.js)
			// into build/, and the JSON in static/data/ is copied as is. No server at runtime.
			adapter: adapter({ fallback: '404.html' })
		})
	],
	// ECharts is most of the dashboard's JavaScript (~600 kB, ~200 kB gzipped), even with only the
	// charts it uses (src/lib/echarts.js).
	build: { chunkSizeWarningLimit: 1000 }
});
