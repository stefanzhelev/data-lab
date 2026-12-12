<!--
	The dbt catalog: every model, source, test and project macro (catalog.json, from the dbt manifest),
	grouped by source like the lineage. The search box filters it in place (catalog-search.js) and opens
	the sources with matches (a catalog of one source, on a dashboard, starts open); ⌘K opens the quick search (CatalogSearch.svelte). The search, type and
	opened entry are kept in the URL (?q=, ?type=, ?entry=), so a search can be shared.
-->
<script>
	import { onMount, tick, untrack } from 'svelte';
	import { afterNavigate, replaceState } from '$app/navigation';
	import Dropdown from '#lib/Dropdown.svelte';
	import PillRow from '#lib/PillRow.svelte';
	import CatalogEntry from './CatalogEntry.svelte';
	import CatalogSearch from './CatalogSearch.svelte';
	import { TYPES, buildIndex, excerpt, highlight, matchedColumns, orderGroups, search } from './catalog-search.js';

	/**
	 * @type {{
	 *   entries: import('./catalog-search.js').Entry[],
	 *   title: (group: string) => string,
	 *   checks: Map<string, Record<string, any>>,
	 *   onshow: (id: string) => void
	 * }}
	 */
	let { entries, title, checks, onshow } = $props();

	const PAGE = 25; // entries shown per source before "Show all"
	const ALL = 'All sources';

	const byId = $derived(new Map(entries.map((e) => [e.id, e])));
	const index = $derived(buildIndex(entries));
	// the tests on each entry, and what reads each one (models only: tests are listed apart)
	const testsOn = $derived.by(() => {
		/** @type {Map<string, import('./catalog-search.js').Entry[]>} */
		const m = new Map();
		for (const e of entries) if (e.type === 'test') for (const id of e.depends_on) m.set(id, [...(m.get(id) ?? []), e]);
		return m;
	});
	const readBy = $derived.by(() => {
		/** @type {Map<string, string[]>} */
		const m = new Map();
		for (const e of entries) {
			if (e.type !== 'model') continue;
			for (const id of e.depends_on) m.set(id, [...(m.get(id) ?? []), e.id]);
			for (const mac of e.macros) m.set(`macro:${mac}`, [...(m.get(`macro:${mac}`) ?? []), e.id]);
		}
		return m;
	});
	const groupOrder = $derived(orderGroups([...new Set(entries.map((e) => e.group))], title));

	let query = $state('');
	/** @type {string | null} */
	let type = $state(null);
	let source = $state(ALL);
	/** @type {string | null} */
	let openEntry = $state(null);
	/** @type {string[]} groups opened by hand (no search) */
	let opened = $state(untrack(() => (groupOrder.length === 1 ? [...groupOrder] : [])));
	/** @type {string[]} groups closed by hand during a search */
	let closed = $state([]);
	/** @type {string[]} groups showing all their entries */
	let full = $state([]);
	/** @type {CatalogSearch | undefined} */
	let quick = $state();

	const hits = $derived(new Map(search(index, query).map((r) => [r.id, r])));
	const searching = $derived(query.trim().length > 0);
	$effect(() => {
		void query;
		closed = [];
	});

	/** @param {import('./catalog-search.js').Entry} e */
	const filtered = (e) => (!type || e.type === type) && (source === ALL || title(e.group) === source);
	const sections = $derived(
		groupOrder
			.map((group) => {
				const all = entries.filter((e) => e.group === group && filtered(e));
				const shown = searching
					? all.filter((e) => hits.has(e.id)).sort((a, b) => (hits.get(b.id)?.score ?? 0) - (hits.get(a.id)?.score ?? 0))
					: all;
				/** @type {Record<string, number>} */
				const counts = {};
				for (const e of all) counts[e.type] = (counts[e.type] ?? 0) + 1;
				return { group, all, shown, counts };
			})
			.filter((s) => s.shown.length)
	);
	const matches = $derived(sections.reduce((n, s) => n + s.shown.length, 0));
	/** @param {string} group */
	const isOpen = (group) => (searching ? !closed.includes(group) : opened.includes(group));
	/** @param {string} group */
	function toggle(group) {
		if (searching) closed = closed.includes(group) ? closed.filter((g) => g !== group) : [...closed, group];
		else opened = opened.includes(group) ? opened.filter((g) => g !== group) : [...opened, group];
	}
	/** @param {Record<string, number>} counts */
	const countLine = (counts) =>
		TYPES.filter((t) => counts[t.key])
			.map((t) => `${counts[t.key]} ${counts[t.key] === 1 ? t.label.toLowerCase().slice(0, -1) : t.label.toLowerCase()}`)
			.join(' · ');

	/** Open an entry: lift the filters that hide it, open its source, and scroll to it. @param {string} id */
	export async function reveal(id) {
		const e = byId.get(id);
		if (!e) return;
		if (type && e.type !== type) type = null;
		if (source !== ALL && title(e.group) !== source) source = ALL;
		if (searching && !hits.has(id)) query = '';
		if (searching) closed = closed.filter((g) => g !== e.group);
		else if (!opened.includes(e.group)) opened = [...opened, e.group];
		const s = sections.find((x) => x.group === e.group);
		const at = s ? s.shown.findIndex((x) => x.id === id) : -1;
		if (at >= PAGE && !full.includes(e.group)) full = [...full, e.group];
		openEntry = id;
		await tick();
		document.getElementById(`catalog-${id}`)?.scrollIntoView({ behavior: 'smooth', block: 'start' });
	}

	// the URL: read once mounted (prerendered pages have no query string), then kept in step
	let ready = $state(false);
	function readUrl() {
		const q = new URLSearchParams(location.search);
		query = q.get('q') ?? '';
		const t = q.get('type');
		type = TYPES.some((x) => x.key === t) ? t : null;
		const entry = q.get('entry');
		ready = true;
		if (entry && byId.has(entry)) reveal(entry);
	}
	onMount(readUrl);
	afterNavigate(({ type: nav }) => nav !== 'enter' && readUrl());
	$effect(() => {
		if (!ready) return;
		const url = new URL(location.href);
		for (const [key, value] of /** @type {const} */ ([['q', query.trim()], ['type', type], ['entry', openEntry]])) {
			if (value) url.searchParams.set(key, value);
			else url.searchParams.delete(key);
		}
		if (url.href !== location.href) replaceState(url, {});
	});
</script>

{#snippet marked(/** @type {string} */ text, /** @type {string[]} */ terms)}
	{#each highlight(text, terms) as part, i (i)}{#if part.hit}<mark>{part.text}</mark>{:else}{part.text}{/if}{/each}
{/snippet}

<CatalogSearch bind:this={quick} {index} {byId} {title} onpick={reveal} />

<div class="toolbar">
	<label class="search">
		<span class="sr-only">Search the catalog</span>
		<input type="search" placeholder="Filter by name, column or description" bind:value={query} autocomplete="off" spellcheck="false" />
	</label>
	<button type="button" class="quick" onclick={() => quick?.open()}>Quick search <kbd>⌘K</kbd></button>
	{#if groupOrder.length > 1}<Dropdown label="Source" options={[ALL, ...groupOrder.map(title)]} bind:value={source} />{/if}
</div>
<div class="types">
	<PillRow label="Type" allLabel="Everything" items={TYPES} bind:selected={type} />
</div>
<p class="summary">
	{#if searching}
		{matches} {matches === 1 ? 'match' : 'matches'} for “{query.trim()}” in {sections.length}
		{sections.length === 1 ? 'source' : 'sources'}.
	{:else}
		{matches} definitions in {sections.length} {sections.length === 1 ? "group" : "groups"}. Open a source to list them, or search.
	{/if}
</p>

<div class="catalog">
	{#each sections as s (s.group)}
		{@const open = isOpen(s.group)}
		<section class="group" class:open>
			<button type="button" class="group-head" aria-expanded={open} onclick={() => toggle(s.group)}>
				<span class="chevron" aria-hidden="true">{open ? '▾' : '▸'}</span>
				<span class="title">{title(s.group)}</span>
				<span class="counts">
					{#if searching}{s.shown.length} {s.shown.length === 1 ? 'match' : 'matches'} · {/if}{countLine(s.counts)}
				</span>
			</button>
			{#if open}
				{@const rows = full.includes(s.group) ? s.shown : s.shown.slice(0, PAGE)}
				<ul>
					{#each rows as e (e.id)}
						{@const terms = hits.get(e.id)?.terms ?? []}
						{@const cols = searching ? matchedColumns(e, terms).slice(0, 6) : []}
						<li id="catalog-{e.id}" class:current={openEntry === e.id}>
							<button
								type="button"
								class="row"
								aria-expanded={openEntry === e.id}
								onclick={() => (openEntry = openEntry === e.id ? null : e.id)}
							>
								<span class="line">
									<span class="name">{@render marked(e.name, terms)}</span>
									<span class="badge {e.type}">{e.type}</span>
									{#if e.folder && e.type === 'model'}<span class="folder">{e.folder}</span>{/if}
									{#if e.test && e.test !== 'singular'}<span class="folder">{e.test}</span>{/if}
								</span>
								{#if e.description}
									<span class="text">{@render marked(excerpt(e.description, terms, 180), terms)}</span>
								{/if}
								{#if cols.length}
									<span class="cols">
										{#each cols as [name] (name)}<span>↳ {@render marked(name, terms)}</span>{/each}
									</span>
								{/if}
							</button>
							{#if openEntry === e.id}
								<CatalogEntry
									entry={e}
									{byId}
									tests={testsOn.get(e.id) ?? []}
									referencedBy={readBy.get(e.id) ?? []}
									{checks}
									{terms}
									onopen={reveal}
									{onshow}
								/>
							{/if}
						</li>
					{/each}
				</ul>
				{#if s.shown.length > rows.length}
					<button type="button" class="more" onclick={() => (full = [...full, s.group])}>Show all {s.shown.length}</button>
				{/if}
			{/if}
		</section>
	{:else}
		<p class="empty">Nothing matches “{query.trim()}”{type || source !== ALL ? ' with these filters' : ''}.</p>
	{/each}
</div>

<style>
	.toolbar {
		display: flex;
		flex-wrap: wrap;
		align-items: end;
		gap: 0.75rem 1rem;
		margin: 0.75rem 0 0.5rem;
	}
	.search {
		flex: 1 1 18rem;
	}
	.search input {
		width: 100%;
		box-sizing: border-box;
		font: inherit;
		padding: 0.45rem 0.7rem;
		border: 1px solid var(--border);
		border-radius: 6px;
		background: var(--surface);
		color: var(--text);
	}
	.search input:focus {
		outline: 2px solid color-mix(in srgb, var(--accent) 50%, transparent);
		border-color: var(--accent);
	}
	.quick {
		font: inherit;
		font-size: 0.875rem;
		padding: 0.4rem 0.7rem;
		border: 1px solid var(--border);
		border-radius: 6px;
		background: var(--surface);
		color: var(--muted);
		cursor: pointer;
	}
	.quick:hover {
		color: var(--text);
		border-color: var(--muted);
	}
	kbd {
		font: 0.75rem ui-monospace, monospace;
		margin-left: 0.3rem;
		padding: 0 0.3rem;
		border: 1px solid var(--border);
		border-radius: 4px;
	}
	.types {
		margin: 0.5rem 0;
	}
	.summary,
	.empty {
		color: var(--muted);
		font-size: 0.875rem;
	}
	.catalog {
		display: grid;
		gap: 0.5rem;
	}
	.group {
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--surface);
	}
	.group-head {
		display: flex;
		align-items: baseline;
		flex-wrap: wrap;
		gap: 0.25rem 0.6rem;
		width: 100%;
		padding: 0.6rem 0.9rem;
		font: inherit;
		text-align: left;
		color: var(--text);
		background: none;
		border: 0;
		cursor: pointer;
	}
	.chevron {
		color: var(--muted);
		width: 0.8rem;
	}
	.title {
		font-weight: 600;
	}
	.counts {
		margin-left: auto;
		font-size: 0.8125rem;
		color: var(--muted);
	}
	ul {
		list-style: none;
		margin: 0;
		padding: 0 0.9rem 0.5rem;
	}
	li {
		border-top: 1px solid var(--border);
		scroll-margin-top: 5rem;
	}
	li.current > .row .name {
		color: var(--accent);
	}
	.row {
		display: flex;
		flex-direction: column;
		gap: 0.15rem;
		width: 100%;
		padding: 0.5rem 0;
		font: inherit;
		text-align: left;
		color: var(--text);
		background: none;
		border: 0;
		cursor: pointer;
	}
	.row:hover .name {
		text-decoration: underline;
	}
	.line {
		display: flex;
		align-items: baseline;
		flex-wrap: wrap;
		gap: 0.2rem 0.5rem;
	}
	.name {
		font: 600 0.875rem ui-monospace, monospace;
		overflow-wrap: anywhere;
	}
	.badge,
	.folder {
		font-size: 0.6875rem;
		padding: 0 0.4rem;
		border-radius: 999px;
		border: 1px solid var(--border);
		color: var(--muted);
	}
	.badge.model {
		color: #4f7cff;
		border-color: color-mix(in srgb, #4f7cff 50%, transparent);
	}
	.badge.source {
		color: var(--muted);
	}
	.badge.test {
		color: #2aa198;
		border-color: color-mix(in srgb, #2aa198 50%, transparent);
	}
	.badge.macro {
		color: var(--accent);
		border-color: color-mix(in srgb, var(--accent) 50%, transparent);
	}
	.text {
		font-size: 0.8125rem;
		color: var(--muted);
		max-width: 56rem;
	}
	.cols {
		display: flex;
		flex-wrap: wrap;
		gap: 0.1rem 0.75rem;
		font: 0.75rem ui-monospace, monospace;
		color: var(--muted);
	}
	.more {
		margin: 0 0.9rem 0.75rem;
		font: inherit;
		font-size: 0.8125rem;
		padding: 0.3rem 0.6rem;
		border: 1px solid var(--border);
		border-radius: 6px;
		background: var(--page);
		color: var(--text);
		cursor: pointer;
	}
	mark {
		background: color-mix(in srgb, var(--accent) 28%, transparent);
		color: inherit;
		border-radius: 2px;
	}
	.sr-only {
		position: absolute;
		width: 1px;
		height: 1px;
		overflow: hidden;
		clip: rect(0 0 0 0);
		white-space: nowrap;
	}
</style>
