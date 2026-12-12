<!--
	One dbt definition of the catalog, opened: what it is, its columns and the tests on each, the tests
	on it and their latest results, what it reads and what reads it, where its code is and its SQL
	(sql.js, fetched the first time any is asked for). Names of other definitions open them.
-->
<script>
	import { REPO } from '#lib/cards.js';
	import { format } from '#lib/format.js';
	import { highlight } from './catalog-search.js';
	import { when } from './format.js';
	import { sqlOf } from './sql.js';

	/**
	 * @type {{
	 *   entry: import('./catalog-search.js').Entry,
	 *   byId: Map<string, import('./catalog-search.js').Entry>,
	 *   tests: import('./catalog-search.js').Entry[],
	 *   referencedBy: string[],
	 *   checks: Map<string, Record<string, any>>,
	 *   terms: string[],
	 *   onopen: (id: string) => void,
	 *   onshow: (id: string) => void
	 * }}
	 */
	let { entry, byId, tests, referencedBy, checks, terms, onopen, onshow } = $props();

	/** The tests on each column, by column name. */
	const columnTests = $derived.by(() => {
		/** @type {Map<string, import('./catalog-search.js').Entry[]>} */
		const m = new Map();
		for (const t of tests) if (t.column) m.set(t.column, [...(m.get(t.column) ?? []), t]);
		return m;
	});
	// the asset to show in the lineage: the entry, or for a test the model it tests
	const lineageId = $derived(entry.in_graph ? entry.id : entry.depends_on.find((id) => byId.get(id)?.in_graph));
	const check = $derived(entry.type === 'test' ? checks.get(entry.name) : undefined);

	/** @type {string | null} */
	let sql = $state(null);
	let showSql = $state(false);
	$effect(() => {
		void entry.id;
		showSql = false;
		sql = null;
	});
	async function loadSql() {
		showSql = true;
		sql = await sqlOf(entry.id);
	}
	const hasSql = $derived(entry.type === 'model' || entry.type === 'macro' || entry.test === 'singular');

	/** @param {string} id */
	const label = (id) => byId.get(id)?.name ?? id;
	/** @param {string | undefined} status */
	const mark = (status) => (status === 'passed' ? '✓' : status === 'failed' ? '✕' : '·');
</script>

{#snippet marked(/** @type {string | null | undefined} */ text)}
	{#each highlight(text, terms) as part, i (i)}{#if part.hit}<mark>{part.text}</mark>{:else}{part.text}{/if}{/each}
{/snippet}

{#snippet links(/** @type {string} */ title, /** @type {string[]} */ ids)}
	{#if ids.length}
		<h4>{title} <span class="muted">{ids.length}</span></h4>
		<ul class="links">
			{#each ids as id (id)}
				<li>
					{#if byId.has(id)}
						<button type="button" class="link mono" onclick={() => onopen(id)}>{label(id)}</button>
						<span class="muted">{byId.get(id)?.type}</span>
					{:else}<span class="mono">{id}</span>{/if}
				</li>
			{/each}
		</ul>
	{/if}
{/snippet}

<div class="entry">
	{#if entry.description}<p class="description">{@render marked(entry.description)}</p>{/if}

	<dl>
		{#if entry.relation}
			<dt>{entry.type === 'source' ? 'Source' : 'Relation'}</dt>
			<dd class="mono">{entry.relation}</dd>
		{/if}
		{#if entry.folder}
			<dt>Folder</dt>
			<dd>{entry.folder}</dd>
		{/if}
		{#if entry.type === 'test'}
			<dt>Test</dt>
			<dd>{entry.test}{#if entry.column} on <span class="mono">{entry.column}</span>{/if}</dd>
			<dt>Latest result</dt>
			<dd class={check?.status ?? ''}>
				{#if check?.status === 'passed'}Passed {when(check.at)} UTC
				{:else if check?.status === 'failed'}Failed {when(check.at)} UTC{#if check.failed_rows != null}, {format(check.failed_rows, 'num0')} rows{/if}
				{:else}Not run yet{/if}
			</dd>
		{/if}
		{#if entry.location}
			<dt>Reads</dt>
			<dd class="mono small">{entry.location}</dd>
		{/if}
		{#if entry.tags.length}
			<dt>Tags</dt>
			<dd>{entry.tags.join(', ')}</dd>
		{/if}
		<dt>Code</dt>
		<dd><a href="{REPO}/blob/main/{entry.code}" target="_blank" rel="noopener">{entry.code}</a></dd>
	</dl>

	{#if entry.columns.length}
		<h4>{entry.type === 'macro' ? 'Arguments' : 'Columns'} <span class="muted">{entry.columns.length}</span></h4>
		<table>
			<thead><tr><th>Name</th><th>Description</th>{#if entry.type !== 'macro'}<th>Tests</th>{/if}</tr></thead>
			<tbody>
				{#each entry.columns as [name, description, type] (name)}
					<tr>
						<td class="mono">{@render marked(name)}{#if type}<span class="muted"> {type}</span>{/if}</td>
						<td>{@render marked(description)}</td>
						{#if entry.type !== 'macro'}
							<td>
								{#each columnTests.get(name) ?? [] as t (t.id)}
									{@const c = checks.get(t.name)}
									<button type="button" class="badge {c?.status ?? ''}" title={t.name} onclick={() => onopen(t.id)}>
										{mark(c?.status)} {t.test}
									</button>
								{/each}
							</td>
						{/if}
					</tr>
				{/each}
			</tbody>
		</table>
	{/if}

	{#if tests.length}
		{@const passed = tests.filter((t) => checks.get(t.name)?.status === 'passed').length}
		<h4>Tests <span class="muted">{passed}/{tests.length} passed on their latest run</span></h4>
		<ul class="tests">
			{#each tests as t (t.id)}
				{@const c = checks.get(t.name)}
				<li class={c?.status ?? ''}>
					<span class="mark" aria-hidden="true">{mark(c?.status)}</span>
					<button type="button" class="link mono" onclick={() => onopen(t.id)}>{t.name}</button>
				</li>
			{/each}
		</ul>
	{/if}

	{@render links(entry.type === 'test' ? 'Tests' : 'Reads', entry.depends_on)}
	{@render links('Read by', referencedBy)}
	{@render links('Macros', entry.macros.map((m) => `macro:${m}`))}

	<div class="actions">
		{#if lineageId}
			<button type="button" class="action" onclick={() => onshow(lineageId)}>Show in data status ↑</button>
		{/if}
		{#if hasSql && !showSql}
			<button type="button" class="action" onclick={loadSql}>Show the SQL</button>
		{/if}
	</div>
	{#if showSql}
		{#if sql === null}<p class="muted">Loading…</p>
		{:else if sql}<pre>{sql}</pre>
		{:else}<p class="muted">No SQL exported for this one.</p>{/if}
	{/if}
</div>

<style>
	.entry {
		padding: 0.25rem 0 0.75rem;
		font-size: 0.875rem;
	}
	.description {
		margin: 0 0 0.5rem;
		max-width: 52rem;
	}
	dl {
		display: grid;
		grid-template-columns: auto 1fr;
		gap: 0.25rem 0.75rem;
		margin: 0.5rem 0 0;
	}
	dt {
		color: var(--muted);
	}
	dd {
		margin: 0;
		overflow-wrap: anywhere;
	}
	h4 {
		margin: 1rem 0 0.35rem;
		font-size: 0.875rem;
	}
	.mono {
		font-family: ui-monospace, monospace;
		font-size: 0.8125rem;
	}
	.small {
		font-size: 0.75rem;
	}
	.muted {
		color: var(--muted);
		font-weight: normal;
	}
	.passed {
		color: var(--good);
	}
	.failed {
		color: var(--critical);
	}
	mark {
		background: color-mix(in srgb, var(--accent) 28%, transparent);
		color: inherit;
		border-radius: 2px;
	}
	table {
		width: 100%;
		border-collapse: collapse;
	}
	th {
		text-align: left;
		font-weight: 600;
		color: var(--muted);
		font-size: 0.8125rem;
		border-bottom: 1px solid var(--border);
		padding: 0.3rem 0.5rem 0.3rem 0;
	}
	td {
		vertical-align: top;
		border-bottom: 1px solid var(--border);
		padding: 0.3rem 0.5rem 0.3rem 0;
		overflow-wrap: anywhere;
	}
	.badge {
		font: inherit;
		font-size: 0.75rem;
		margin: 0 0.25rem 0.2rem 0;
		padding: 0.05rem 0.4rem;
		border: 1px solid var(--border);
		border-radius: 999px;
		background: none;
		color: var(--muted);
		cursor: pointer;
		white-space: nowrap;
	}
	.badge.passed {
		color: var(--good);
	}
	.badge.failed {
		color: var(--critical);
		border-color: var(--critical);
	}
	ul {
		list-style: none;
		margin: 0;
		padding: 0;
	}
	.links li,
	.tests li {
		display: flex;
		gap: 0.4rem;
		align-items: baseline;
		padding: 0.1rem 0;
		overflow-wrap: anywhere;
	}
	.tests .passed .mark {
		color: var(--good);
	}
	.link {
		border: 0;
		background: none;
		padding: 0;
		color: var(--accent);
		cursor: pointer;
		text-align: left;
		overflow-wrap: anywhere;
	}
	.link:hover {
		text-decoration: underline;
	}
	.actions {
		display: flex;
		gap: 0.5rem;
		margin-top: 0.9rem;
	}
	.action {
		font: inherit;
		padding: 0.3rem 0.6rem;
		border: 1px solid var(--border);
		border-radius: 6px;
		background: var(--page);
		color: var(--text);
		cursor: pointer;
	}
	.action:hover {
		border-color: var(--muted);
	}
	pre {
		margin: 0.5rem 0 0;
		padding: 0.6rem;
		font-size: 0.75rem;
		background: var(--page);
		border: 1px solid var(--border);
		border-radius: 6px;
		overflow: auto;
		max-height: 28rem;
	}
</style>
