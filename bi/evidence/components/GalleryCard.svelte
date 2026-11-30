<!--
	A gallery card for the index page, styled like the barnacles gallery cards.
	The image is the page's own thumbnail.png / thumbnail-dark.png from its folder under pages/, or the
	defaults in static/ (see thumbnail() in cards.js).

	Two kinds of labels: `topic` is a text pill (e.g. "Energy"); `stack` lists the tools the
	page is built with, shown as small icons on the same line (names are the keys of STACK below).

	Used by Gallery.svelte; on its own:
	<GalleryCard title="Electricity transition" href="/energy/electricity-transition"
		topic="Energy" stack={['evidence', 'duckdb']} description="…" />
-->
<script context="module">
	const ASSETS = 'https://assets.stefanzhelev.com/logos';
	// Stack icons: logos from assets.stefanzhelev.com (32px files, shown at 20px), with a separate
	// file per theme where the logo is one colour. `light` is used on the light theme, `dark` on the dark.
	// DuckDB has no logo there yet, so it is drawn inline; on the dark theme its black disc gets a
	// light ring so it doesn't disappear into the background.
	const duckdb = (ring) =>
		'data:image/svg+xml,' +
		encodeURIComponent(
			`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><circle cx="16" cy="16" r="15" fill="#000" stroke="${ring}" stroke-width="2"/>` +
				'<circle cx="13" cy="16" r="7" fill="#fff100"/><rect x="21.5" y="13.5" width="5.5" height="5" rx="2.5" fill="#fff100"/></svg>'
		);
	/** @type {Record<string, {name: string, light: string, dark: string}>} */
	export const STACK = {
		evidence: { name: 'Evidence', light: `${ASSETS}/evidence/evidence_light_32x32.png`, dark: `${ASSETS}/evidence/evidence_32x32.png` },
		duckdb: { name: 'DuckDB', light: duckdb('#000'), dark: duckdb('#9ca3af') },
		marimo: { name: 'marimo', light: `${ASSETS}/marimo/marimo_32x32.png`, dark: `${ASSETS}/marimo/marimo_32x32.png` },
		observable: { name: 'Observable Framework', light: `${ASSETS}/observable/observable_light_32x32.png`, dark: `${ASSETS}/observable/observable_32x32.png` },
		dbt: { name: 'dbt', light: `${ASSETS}/dbt/dbt_32x32.png`, dark: `${ASSETS}/dbt/dbt_32x32.png` },
		dagster: { name: 'Dagster', light: `${ASSETS}/dagster/dagster_32x32.png`, dark: `${ASSETS}/dagster/dagster_32x32.png` },
		ducklake: { name: 'DuckLake', light: `${ASSETS}/ducklake/ducklake_32x32.png`, dark: `${ASSETS}/ducklake/ducklake_32x32.png` }
	};
</script>

<script>
	import { addBasePath } from '@evidence-dev/sdk/utils/svelte';
	import { thumbnail } from './cards.js';

	export let title;
	export let href; // page path inside the Evidence site, e.g. /energy/electricity-transition
	export let thumbOf = href; // the page whose thumbnail to show (the demo cards borrow real ones)
	export let description = '';
	export let topic = undefined; // text label, e.g. "Energy"
	/** @type {string[]} */
	export let stack = []; // keys of STACK, e.g. ['evidence', 'duckdb']

	$: url = addBasePath(href);
	$: image = thumbnail(thumbOf);
	$: tools = stack.map((key) => {
		if (!STACK[key]) throw new Error(`GalleryCard: unknown stack "${key}"; known: ${Object.keys(STACK).join(', ')}`);
		return STACK[key];
	});
</script>

<div
	class="group flex flex-col overflow-hidden rounded-lg border border-base-300 bg-base-100 transition-colors hover:border-primary"
>
	<a href={url} class="block aspect-video overflow-hidden border-b border-base-300 bg-base-200" aria-label={title}>
		<img src={image.light} alt="" class="block h-full w-full object-cover object-top dark:hidden" loading="lazy" />
		<img src={image.dark} alt="" class="hidden h-full w-full object-cover object-top dark:block" loading="lazy" />
	</a>
	<div class="flex flex-1 flex-col gap-2 p-5">
		<a href={url} class="text-lg font-semibold text-base-content no-underline group-hover:text-primary">
			{title}
		</a>
		{#if description}
			<p class="m-0 text-base leading-snug text-base-content-muted">{description}</p>
		{/if}
		<div class="mt-auto flex flex-wrap items-center gap-3 pt-2 text-sm">
			{#if topic}
				<span class="rounded-full border border-base-300 px-2 py-0.5 font-mono text-base-content-muted">{topic}</span>
			{/if}
			{#if tools.length}
				<ul class="m-0 flex list-none items-center gap-2 p-0" aria-label="Built with">
					{#each tools as tool (tool.name)}
						<li class="m-0 p-0" title={tool.name}>
							<img src={tool.light} alt={tool.name} width="20" height="20" class="block h-5 w-5 dark:hidden" />
							<img src={tool.dark} alt={tool.name} width="20" height="20" class="hidden h-5 w-5 dark:block" />
						</li>
					{/each}
				</ul>
			{/if}
		</div>
	</div>
</div>
