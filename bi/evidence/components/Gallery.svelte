<!--
	The index page's gallery: two filter lines, then a responsive grid of GalleryCards (one column
	on phones, two on tablets, three on laptops, four on wide screens).
	Line 1 picks a topic, line 2 a technology (icon and name); each is one line of pills, with the
	ones that don't fit under "More" (PillRow). Both lists come from the cards themselves, in the
	order they first appear, and the two filters combine.
	The filters live in the URL: ?topic=Energy&technology=duckdb (a STACK key); a missing parameter
	means all. Picking a pill rewrites the URL in place (no new history entry, no page load), and
	links like the breadcrumbs' topic (galleryQuery in cards.js) open the gallery pre-filtered.
	Used as a single line in markdown (<Gallery items={cards}/>), so no HTML block has to survive
	the markdown parser. `items` is a list of GalleryCard props.
-->
<script>
	import { onDestroy, onMount } from 'svelte';
	import { afterNavigate, replaceState } from '$app/navigation';
	import GalleryCard, { STACK } from './GalleryCard.svelte';
	import PillRow from './PillRow.svelte';
	import { galleryFilters } from './cards.js';

	/** @type {Array<{title: string, href: string, thumbOf?: string, description?: string, topic?: string, stack?: string[]}>} */
	export let items = [];

	const unique = (values) => [...new Set(values)];
	$: topics = unique(items.map((i) => i.topic).filter(Boolean)).map((t) => ({ key: t, label: t }));
	$: techs = unique(items.flatMap((i) => i.stack ?? []))
		.filter((key) => STACK[key])
		.map((key) => ({ key, label: STACK[key].name, icon: STACK[key] }));

	/** @type {string | null} */
	let topic = null;
	/** @type {string | null} */
	let technology = null;
	$: shown = items.filter(
		(i) => (!topic || i.topic === topic) && (!technology || (i.stack ?? []).includes(technology))
	);

	// URL -> filters on every arrival: on mount (first load, or a link from another page such as
	// the breadcrumbs' topic: Evidence renders the page only once that navigation is over, so it
	// is not seen by afterNavigate) and after navigations while mounted (the logo back to plain /).
	// Read from location, not $page.url: the page is prerendered, where the query isn't available.
	let ready = false;
	function readUrl() {
		const q = new URLSearchParams(location.search);
		topic = q.get('topic');
		technology = q.get('technology');
		ready = true;
	}
	onMount(readUrl);
	afterNavigate(readUrl);

	// filters -> URL, keeping any other parameters (e.g. ?demo)
	function syncUrl(topic, technology) {
		if (!ready) return;
		const url = new URL(location.href);
		for (const [key, value] of [['topic', topic], ['technology', technology]]) {
			if (value) url.searchParams.set(key, value);
			else url.searchParams.delete(key);
		}
		url.search = url.searchParams.toString().replace(/=(?=&|$)/g, ''); // keep ?demo, not ?demo=
		if (url.href !== location.href) replaceState(url, {});
	}
	$: syncUrl(topic, technology);

	// for the header breadcrumbs (Home › Energy while a topic is picked)
	$: galleryFilters.set({ topic, technology });
	onDestroy(() => galleryFilters.set(null));
</script>

<div class="not-prose mt-2 flex flex-col gap-3">
	<PillRow label="Topic" allLabel="All topics" items={topics} bind:selected={topic} />
	<PillRow label="Technology" allLabel="All technologies" items={techs} bind:selected={technology} />
</div>

{#if shown.length}
	<div class="not-prose mt-6 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
		{#each shown as item (item.href)}
			<GalleryCard {...item} />
		{/each}
	</div>
{:else}
	<!-- tall enough for an open "More" menu to hang over it without making the page scroll -->
	<div
		class="not-prose mt-6 flex min-h-[24rem] flex-col items-center justify-center gap-3 rounded-lg border border-dashed border-base-300 text-base text-base-content-muted"
	>
		<p class="m-0">Nothing matches these filters.</p>
		<button type="button" class="text-primary hover:underline" on:click={() => ((topic = null), (technology = null))}>
			Show all
		</button>
	</div>
{/if}
