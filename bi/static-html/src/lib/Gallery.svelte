<!--
	The home page's gallery (like bi/evidence/components/Gallery.svelte): two filter lines, a topic
	and a technology (icon and name), then a grid of GalleryCards. Both lists come from the cards
	themselves: topics FIRST_TOPICS first, then alphabetically; technologies FEATURED first, in that order and the only
	ones on the line, then the rest (in More) by how many pages use them, alphabetically on ties. The
	two filters combine.
	The filters live in the URL, ?topic=Energy&technology=duckdb (a STACK key in stack.js); a missing
	parameter means all. Picking a pill rewrites the URL in place (no history entry, no page load),
	and links such as the header's topic crumb (galleryQuery in cards.js) open the gallery filtered.
-->
<script>
	import { onMount } from 'svelte';
	import { afterNavigate, replaceState } from '$app/navigation';
	import GalleryCard from './GalleryCard.svelte';
	import PillRow from './PillRow.svelte';
	import { FEATURED, STACK } from './stack.js';

	/** @type {{items: import('./cards.js').Card[]}} */
	let { items } = $props();

	// FEATURED (stack.js) are the technologies shown on the filter line, in that order; the others are in its More menu.
	const featured = (/** @type {string} */ key) => {
		const i = FEATURED.indexOf(key);
		return i < 0 ? FEATURED.length : i;
	};

	const unique = (/** @type {string[]} */ values) => [...new Set(values)];
	// alphabetical, ignoring case ("dbt" sorts with the Ds)
	const byName = (/** @type {string} */ a, /** @type {string} */ b) => a.localeCompare(b, 'en', { sensitivity: 'base' });
	// topics that lead the topic line, in this order; the rest follow alphabetically
	const FIRST_TOPICS = ['Data Engineering'];
	const topicRank = (/** @type {string} */ t) => {
		const i = FIRST_TOPICS.indexOf(t);
		return i < 0 ? FIRST_TOPICS.length : i;
	};
	const topics = $derived(
		unique(items.map((i) => i.topic).filter(Boolean))
			.sort((a, b) => topicRank(a) - topicRank(b) || byName(a, b))
			.map((t) => ({ key: t, label: t }))
	);
	const techs = $derived.by(() => {
		/** @type {Map<string, number>} */
		const pages = new Map();
		for (const key of items.flatMap((i) => unique(i.stack))) pages.set(key, (pages.get(key) ?? 0) + 1);
		return [...pages.keys()]
			.filter((key) => STACK[key])
			.map((key) => ({ key, label: STACK[key].name, icon: STACK[key], pages: pages.get(key) ?? 0 }))
			.sort((a, b) => featured(a.key) - featured(b.key) || b.pages - a.pages || byName(a.label, b.label))
			.map(({ pages: _, ...tech }) => tech);
	});

	/** @type {string | null} */
	let topic = $state(null);
	/** @type {string | null} */
	let technology = $state(null);
	const shown = $derived(
		items.filter((i) => (!topic || i.topic === topic) && (!technology || i.stack.includes(technology)))
	);

	// URL -> filters on arrival (first load, or a link from another page) and after navigations while
	// mounted (the logo back to plain /). Read from location: prerendered pages have no query string.
	let ready = $state(false);
	function readUrl() {
		const q = new URLSearchParams(location.search);
		topic = q.get('topic');
		technology = q.get('technology');
		ready = true;
	}
	onMount(readUrl);
	afterNavigate(readUrl);

	// filters -> URL, keeping any other parameters
	$effect(() => {
		if (!ready) return;
		const url = new URL(location.href);
		for (const [key, value] of /** @type {const} */ ([['topic', topic], ['technology', technology]])) {
			if (value) url.searchParams.set(key, value);
			else url.searchParams.delete(key);
		}
		if (url.href !== location.href) replaceState(url, {});
	});
</script>

<div class="filters">
	<PillRow label="Topic" allLabel="All topics" items={topics} bind:selected={topic} />
	<PillRow label="Technology" allLabel="All technologies" items={techs} max={FEATURED.length} bind:selected={technology} />
</div>

{#if shown.length}
	<div class="grid">
		{#each shown as item (item.href)}
			<GalleryCard {...item} />
		{/each}
	</div>
{:else}
	<div class="empty">
		<p>Nothing matches these filters.</p>
		<button type="button" onclick={() => ((topic = null), (technology = null))}>Show all</button>
	</div>
{/if}

<style>
	.filters {
		display: flex;
		flex-direction: column;
		gap: 0.75rem;
		margin-top: 0.5rem;
	}
	.grid {
		display: grid;
		gap: 1.25rem;
		grid-template-columns: repeat(auto-fill, minmax(17rem, 1fr));
		margin-top: 1.5rem;
	}
	/* tall enough for an open "More" menu to hang over it without making the page scroll */
	.empty {
		display: flex;
		flex-direction: column;
		align-items: center;
		justify-content: center;
		gap: 0.75rem;
		min-height: 24rem;
		margin-top: 1.5rem;
		border: 1px dashed var(--border);
		border-radius: 8px;
		color: var(--muted);
	}
	.empty p {
		margin: 0;
	}
	.empty button {
		font: inherit;
		color: var(--accent);
		background: none;
		border: 0;
		cursor: pointer;
	}
	.empty button:hover {
		text-decoration: underline;
	}
</style>
