<!--
	The catalog's quick search, like the search of Astro's docs: ⌘K, Ctrl K or / opens it, results come
	as you type, grouped by source, with what matched highlighted; the arrow keys move and Enter opens a
	result in the catalog. The index is catalog-search.js's, shared with the catalog's own search box.
-->
<script>
	import { tick } from 'svelte';
	import { excerpt, highlight, matchedColumns, search } from './catalog-search.js';

	/**
	 * @type {{
	 *   index: import('minisearch').default,
	 *   byId: Map<string, import('./catalog-search.js').Entry>,
	 *   title: (group: string) => string,
	 *   onpick: (id: string) => void
	 * }}
	 */
	let { index, byId, title, onpick } = $props();

	const LIMIT = 50;
	/** @type {HTMLDialogElement | undefined} */
	let dialog = $state();
	/** @type {HTMLInputElement | undefined} */
	let input = $state();
	/** @type {HTMLElement | undefined} */
	let list = $state();
	let query = $state('');
	let active = $state(0);

	const results = $derived(search(index, query));
	// the best results, grouped by source in the order of each source's best result
	const grouped = $derived.by(() => {
		/** @type {Map<string, {id: string, terms: string[]}[]>} */
		const m = new Map();
		for (const r of results.slice(0, LIMIT)) {
			const e = byId.get(r.id);
			if (e) m.set(e.group, [...(m.get(e.group) ?? []), r]);
		}
		return [...m];
	});
	const flat = $derived(grouped.flatMap(([, rs]) => rs));
	$effect(() => {
		void query;
		active = 0;
	});

	export async function open() {
		if (!dialog || dialog.open) return;
		dialog.showModal();
		await tick();
		input?.select();
	}
	/** @param {string} id */
	function pick(id) {
		dialog?.close();
		onpick(id);
	}

	/** @param {EventTarget | null} t */
	const typing = (t) => t instanceof HTMLElement && (t.isContentEditable || ['INPUT', 'TEXTAREA', 'SELECT'].includes(t.tagName));
	/** @param {KeyboardEvent} e */
	function global(e) {
		if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
			e.preventDefault();
			open();
		} else if (e.key === '/' && !e.metaKey && !e.ctrlKey && !typing(e.target)) {
			e.preventDefault();
			open();
		}
	}
	/** @param {KeyboardEvent} e */
	async function keys(e) {
		if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
			e.preventDefault();
			if (!flat.length) return;
			active = (active + (e.key === 'ArrowDown' ? 1 : flat.length - 1)) % flat.length;
			await tick();
			list?.querySelector('[aria-selected="true"]')?.scrollIntoView({ block: 'nearest' });
		} else if (e.key === 'Enter' && flat[active]) {
			e.preventDefault();
			pick(flat[active].id);
		}
	}
</script>

<svelte:window onkeydown={global} />

{#snippet marked(/** @type {string} */ text, /** @type {string[]} */ terms)}
	{#each highlight(text, terms) as part, i (i)}{#if part.hit}<mark>{part.text}</mark>{:else}{part.text}{/if}{/each}
{/snippet}

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_noninteractive_element_interactions -->
<dialog bind:this={dialog} aria-label="Search the data catalog" onclick={(e) => e.target === dialog && dialog?.close()}>
	<div class="box">
		<div class="field">
			<span aria-hidden="true">⌕</span>
			<input
				bind:this={input}
				bind:value={query}
				onkeydown={keys}
				type="search"
				placeholder="Search models, sources, columns, tests, macros"
				aria-label="Search the data catalog"
				role="combobox"
				aria-expanded={flat.length > 0}
				aria-controls="catalog-search-results"
				aria-activedescendant={flat[active] ? `catalog-search-${active}` : undefined}
				autocomplete="off"
				spellcheck="false"
			/>
			<button type="button" class="esc" onclick={() => dialog?.close()}>Esc</button>
		</div>

		<div class="results" bind:this={list} id="catalog-search-results" role="listbox">
			{#if !query.trim()}
				<p class="hint">Type a model, table, column or word from a description. ↑ ↓ to move, Enter to open.</p>
			{:else if !flat.length}
				<p class="hint">Nothing matches “{query}”.</p>
			{:else}
				{#each grouped as [group, rs] (group)}
					<div class="group" role="presentation">{title(group)}</div>
					{#each rs as r (r.id)}
						{@const e = /** @type {import('./catalog-search.js').Entry} */ (byId.get(r.id))}
						{@const i = flat.indexOf(r)}
						{@const cols = matchedColumns(e, r.terms).slice(0, 4)}
						<button
							type="button"
							id="catalog-search-{i}"
							role="option"
							aria-selected={i === active}
							class="result"
							onmousemove={() => (active = i)}
							onclick={() => pick(r.id)}
						>
							<span class="line">
								<span class="name mono">{@render marked(e.name, r.terms)}</span>
								<span class="type">{e.type}{e.folder ? ` · ${e.folder}` : ''}{e.test && e.test !== 'singular' ? ` · ${e.test}` : ''}</span>
							</span>
							{#if e.description}
								<span class="text">{@render marked(excerpt(e.description, r.terms, 140), r.terms)}</span>
							{/if}
							{#if cols.length}
								<span class="cols">
									{#each cols as [name] (name)}<span class="col mono">↳ {@render marked(name, r.terms)}</span>{/each}
								</span>
							{/if}
						</button>
					{/each}
				{/each}
				{#if results.length > LIMIT}<p class="hint">The best {LIMIT} of {results.length}; type more to narrow them.</p>{/if}
			{/if}
		</div>
	</div>
</dialog>

<style>
	dialog {
		width: min(44rem, calc(100vw - 2rem));
		max-height: min(80vh, 40rem);
		margin: 10vh auto auto;
		padding: 0;
		border: 1px solid var(--border);
		border-radius: 10px;
		background: var(--surface);
		color: var(--text);
		box-shadow: 0 16px 48px rgb(0 0 0 / 0.35);
	}
	dialog::backdrop {
		background: rgb(0 0 0 / 0.45);
	}
	.box {
		display: flex;
		flex-direction: column;
		max-height: min(80vh, 40rem);
	}
	.field {
		display: flex;
		align-items: center;
		gap: 0.6rem;
		padding: 0.75rem 1rem;
		border-bottom: 1px solid var(--border);
		color: var(--muted);
	}
	input {
		flex: 1;
		font: inherit;
		font-size: 1rem;
		border: 0;
		outline: none;
		background: none;
		color: var(--text);
	}
	.esc {
		font: inherit;
		font-size: 0.75rem;
		padding: 0.1rem 0.4rem;
		border: 1px solid var(--border);
		border-radius: 4px;
		background: var(--page);
		color: var(--muted);
		cursor: pointer;
	}
	.results {
		overflow: auto;
		padding: 0.25rem 0.5rem 0.5rem;
	}
	.hint {
		margin: 0.75rem 0.5rem;
		color: var(--muted);
		font-size: 0.875rem;
	}
	.group {
		margin: 0.75rem 0.5rem 0.25rem;
		font-size: 0.75rem;
		font-weight: 600;
		text-transform: uppercase;
		letter-spacing: 0.04em;
		color: var(--accent);
	}
	.result {
		display: flex;
		flex-direction: column;
		gap: 0.15rem;
		width: 100%;
		padding: 0.5rem 0.6rem;
		font: inherit;
		text-align: left;
		color: var(--text);
		background: none;
		border: 1px solid transparent;
		border-radius: 6px;
		cursor: pointer;
	}
	.result[aria-selected='true'] {
		background: color-mix(in srgb, var(--accent) 10%, transparent);
		border-color: color-mix(in srgb, var(--accent) 40%, transparent);
	}
	.line {
		display: flex;
		align-items: baseline;
		justify-content: space-between;
		gap: 0.75rem;
	}
	.name {
		font-weight: 600;
		overflow-wrap: anywhere;
	}
	.type {
		flex-shrink: 0;
		font-size: 0.75rem;
		color: var(--muted);
	}
	.text {
		font-size: 0.8125rem;
		color: var(--muted);
	}
	.cols {
		display: flex;
		flex-wrap: wrap;
		gap: 0.1rem 0.75rem;
		font-size: 0.75rem;
		color: var(--muted);
	}
	.mono {
		font-family: ui-monospace, monospace;
	}
	mark {
		background: color-mix(in srgb, var(--accent) 28%, transparent);
		color: inherit;
		border-radius: 2px;
	}
</style>
