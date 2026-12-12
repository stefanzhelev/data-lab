<!--
	The selected asset, like the sidebar of Dagster's asset graph (SidebarAssetInfo): what it is, where
	its code is, its last materialization, its checks, what it reads and what reads it, and for a dbt
	model its SQL (sql.json, fetched once, when first asked for).
-->
<script>
	import { REPO } from '#lib/cards.js';
	import { format } from '#lib/format.js';
	import { when } from './format.js';
	import { sqlOf } from './sql.js';

	/**
	 * @type {{
	 *   asset: Record<string, any>,
	 *   group: Record<string, any> | undefined,
	 *   checks: Record<string, any>[],
	 *   downstream: string[],
	 *   entry?: import('./catalog-search.js').Entry,
	 *   onselect: (id: string | null) => void,
	 *   oncatalog?: (id: string) => void
	 * }}
	 */
	let { asset, group, checks, downstream, entry, onselect, oncatalog } = $props();

	const LAYERS = {
		raw: 'Raw: the source’s files, cached in S3',
		lake: 'Lake: a dbt model, parquet in S3 and a view in DuckDB',
		curated: 'Curated: a mart as parquet in S3',
		page: 'Page data: JSON in R2',
		other: 'Other'
	};

	/** @type {string | null} */
	let sql = $state(null);
	let showSql = $state(false);
	$effect(() => {
		void asset.id;
		showSql = false;
		sql = null;
	});
	async function loadSql() {
		sql = await sqlOf(asset.id);
	}
</script>

<aside class="details" aria-label="Asset details">
	<div class="head">
		<h3>{asset.id.split('/').at(-1)}</h3>
		<button type="button" class="close" onclick={() => onselect(null)} aria-label="Close">×</button>
	</div>
	<p class="key">{asset.id}</p>
	{#if asset.description}<p>{asset.description}</p>{/if}

	<dl>
		<dt>Group</dt>
		<dd>{group?.title ?? asset.group}</dd>
		<dt>Layer</dt>
		<dd>{LAYERS[/** @type {keyof typeof LAYERS} */ (asset.layer)]}</dd>
		<dt>Kinds</dt>
		<dd>{asset.kinds.join(', ')}</dd>
		{#if asset.code}
			<dt>Code</dt>
			<dd><a href="{REPO}/{asset.code.endsWith('/') ? 'tree' : 'blob'}/main/{asset.code}" target="_blank" rel="noopener">{asset.code}</a></dd>
		{/if}
		<dt>Status</dt>
		<dd class={asset.status}>
			{#if asset.status === 'materialized'}Materialized {when(asset.materialized_at)} UTC
			{:else if asset.status === 'failed'}Failed {when(asset.failed_at)} UTC
			{:else}Never materialized{/if}
		</dd>
		{#if asset.row_count != null}
			<dt>Rows</dt>
			<dd>{format(asset.row_count, 'num0')}</dd>
		{/if}
		{#if asset.run_id}
			<dt>Run</dt>
			<dd class="mono">{asset.run_id.slice(0, 8)} · {group?.job ?? ''}</dd>
		{/if}
	</dl>

	{#if checks.length}
		<h4>Checks <span class="muted">{asset.checks_passed}/{asset.checks_total} passed</span></h4>
		<ul class="checks">
			{#each checks as c (c.check)}
				<li class={c.status ?? 'none'}>
					<span class="mark" aria-hidden="true">{c.status === 'passed' ? '✓' : c.status === 'failed' ? '✕' : '·'}</span>
					<span class="mono">{c.check}</span>
					{#if c.status === 'failed' && c.failed_rows != null}<span class="muted">{format(c.failed_rows, 'num0')} rows</span>{/if}
				</li>
			{/each}
		</ul>
	{/if}

	{#if entry?.columns.length}
		<h4>Columns <span class="muted">{entry.columns.length}</span></h4>
		<ul class="columns">
			{#each entry.columns as [name, description, type] (name)}
				<li>
					<span class="mono">{name}</span>{#if type}<span class="muted"> {type}</span>{/if}
					{#if description}<br /><span class="muted">{description}</span>{/if}
				</li>
			{/each}
		</ul>
	{/if}
	{#if entry && oncatalog}
		<button type="button" class="link" onclick={() => oncatalog(entry.id)}>Open in the data catalog ↓</button>
	{/if}

	{#each [{ title: 'Upstream', ids: asset.upstream }, { title: 'Downstream', ids: downstream }] as side (side.title)}
		<h4>{side.title} <span class="muted">{side.ids.length}</span></h4>
		{#if side.ids.length}
			<ul class="links">
				{#each side.ids as id (id)}
					<li><button type="button" class="link mono" onclick={() => onselect(id)}>{id}</button></li>
				{/each}
			</ul>
		{:else}
			<p class="muted">None</p>
		{/if}
	{/each}

	{#if asset.layer === 'lake'}
		<h4>SQL</h4>
		{#if showSql}
			{#if sql === null}<p class="muted">Loading…</p>
			{:else if sql}<pre>{sql}</pre>
			{:else}<p class="muted">No SQL exported for this model.</p>{/if}
		{:else}
			<button type="button" class="show" onclick={() => ((showSql = true), loadSql())}>Show the model’s SQL</button>
		{/if}
	{/if}
</aside>

<style>
	.details {
		background: var(--surface);
		border: 1px solid var(--border);
		border-radius: 8px;
		padding: 0.75rem 1rem 1rem;
		font-size: 0.875rem;
		overflow: auto;
		max-height: min(75vh, 46rem);
	}
	.head {
		display: flex;
		justify-content: space-between;
		align-items: start;
		gap: 0.5rem;
	}
	h3 {
		margin: 0;
		font: 600 1rem ui-monospace, monospace;
		overflow-wrap: anywhere;
	}
	h4 {
		margin: 1rem 0 0.35rem;
		font-size: 0.875rem;
	}
	.close {
		font: inherit;
		font-size: 1.25rem;
		line-height: 1;
		border: 0;
		background: none;
		color: var(--muted);
		cursor: pointer;
	}
	.key {
		margin: 0.15rem 0 0.5rem;
		color: var(--muted);
		font-family: ui-monospace, monospace;
		font-size: 0.75rem;
		overflow-wrap: anywhere;
	}
	dl {
		display: grid;
		grid-template-columns: auto 1fr;
		gap: 0.25rem 0.75rem;
		margin: 0.75rem 0 0;
	}
	dt {
		color: var(--muted);
	}
	dd {
		margin: 0;
		overflow-wrap: anywhere;
	}
	.materialized {
		color: var(--good);
	}
	.failed {
		color: var(--critical);
	}
	.mono {
		font-family: ui-monospace, monospace;
		font-size: 0.8125rem;
	}
	.muted {
		color: var(--muted);
		font-weight: normal;
	}
	ul {
		list-style: none;
		margin: 0;
		padding: 0;
	}
	.columns li {
		padding: 0.15rem 0;
		overflow-wrap: anywhere;
	}
	.checks li {
		display: flex;
		gap: 0.4rem;
		align-items: baseline;
		overflow-wrap: anywhere;
		padding: 0.1rem 0;
	}
	.checks .passed .mark {
		color: var(--good);
	}
	.checks .failed {
		color: var(--critical);
	}
	.link {
		border: 0;
		background: none;
		padding: 0.1rem 0;
		color: var(--accent);
		cursor: pointer;
		text-align: left;
		overflow-wrap: anywhere;
	}
	.link:hover {
		text-decoration: underline;
	}
	.show {
		font: inherit;
		padding: 0.3rem 0.6rem;
		border: 1px solid var(--border);
		border-radius: 6px;
		background: var(--page);
		color: var(--text);
		cursor: pointer;
	}
	pre {
		margin: 0;
		padding: 0.6rem;
		font-size: 0.75rem;
		background: var(--page);
		border: 1px solid var(--border);
		border-radius: 6px;
		overflow: auto;
		max-height: 24rem;
	}
</style>
