<script>
	// Data Status And Catalog: the lineage view of the data lab's Dagster, as a static page. The graph and its
	// state are exported to JSON by dagster/data_lab_dagster/observability.py; graph-layout.js and
	// LineageGraph.svelte port the layout and look of Dagster's own asset graph (Apache License 2.0).
	import PageTitle from '#lib/PageTitle.svelte';
	import BigValue from '#lib/BigValue.svelte';
	import DataTable from '#lib/DataTable.svelte';
	import Dropdown from '#lib/Dropdown.svelte';
	import { objects } from '#lib/data.js';
	import AssetDetails from './AssetDetails.svelte';
	import Catalog from './Catalog.svelte';
	import LineageGraph from './LineageGraph.svelte';
	import { duration, when } from './format.js';
	import { groupId, layoutAssetGraph, lineageOf } from './graph-layout.js';

	let { data } = $props();

	const assetList = $derived(/** @type {import('./graph-layout.js').Asset[]} */ (objects(data.assets)));
	const assets = $derived(new Map(assetList.map((a) => [a.id, a])));
	const groupList = $derived(objects(data.groups));
	const groups = $derived(new Map(groupList.map((g) => [g.group, g])));
	const checks = $derived(objects(data.checks));
	const meta = $derived(objects(data.meta)[0]);
	const catalogEntries = $derived(/** @type {import('./catalog-search.js').Entry[]} */ (objects(data.catalog)));
	const catalogById = $derived(new Map(catalogEntries.map((e) => [e.id, e])));
	// each check's latest result, by the dbt test's name
	const checkByName = $derived(new Map(checks.map((c) => [c.check, c])));
	/** @param {string} group */
	const groupTitle = (group) =>
		group === 'shared' ? 'Shared macros' : group === 'smoke' ? 'Smoke test' : (groups.get(group)?.title ?? group.replace(/_/g, ' '));
	/** @type {Catalog | undefined} */
	let catalog = $state();

	const groupAssets = $derived.by(() => {
		/** @type {Map<string, Record<string, any>[]>} */
		const m = new Map();
		for (const a of assetList) m.set(a.group, [...(m.get(a.group) ?? []), a]);
		return m;
	});
	const up = $derived(new Map(assetList.map((a) => [a.id, a.upstream])));
	const down = $derived.by(() => {
		/** @type {Map<string, string[]>} */
		const m = new Map();
		for (const a of assetList) for (const u of a.upstream) m.set(u, [...(m.get(u) ?? []), a.id]);
		return m;
	});

	// what the graph shows: every group (collapsed until opened) or one group's assets
	const ALL = 'All sources';
	const sourceOptions = $derived([ALL, ...groupList.map((g) => g.title)]);
	let source = $state(ALL);
	/** @type {string[]} */
	let expanded = $state([]);
	const shown = $derived(source === ALL ? assetList : assetList.filter((a) => groups.get(a.group)?.title === source));
	let aspect = $state(1.7); // the graph's viewport, width / height (LineageGraph binds it)
	const layout = $derived(layoutAssetGraph(shown, new Set(expanded), aspect));

	/** @type {string | null} */
	let selected = $state(null);
	const lineage = $derived.by(() => {
		if (!selected) return null;
		const ids = lineageOf(selected, up, down);
		// a collapsed group lights up with the assets in it
		for (const id of [...ids]) ids.add(groupId(assets.get(id)?.group ?? ''));
		return ids;
	});

	/** Select an asset; its group opens if it was collapsed. @param {string | null} id */
	function select(id) {
		selected = id;
		const a = id ? assets.get(id) : null;
		if (!a) return;
		if (source !== ALL && groups.get(a.group)?.title !== source) source = ALL;
		// in the overview, open the asset's group (one source's graph has no group boxes)
		if (source === ALL && !expanded.includes(a.group)) expanded = [...expanded, a.group];
	}
	/** Show an asset in the lineage graph, from the catalog. @param {string} id */
	function showInLineage(id) {
		select(id);
		document.getElementById('data-status-graph')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
	}
	/** @param {string} group */
	const toggle = (group) => (expanded = expanded.includes(group) ? expanded.filter((g) => g !== group) : [...expanded, group]);

	// the numbers on top
	const materialized = $derived(assetList.filter((a) => a.status === 'materialized').length);
	const failedAssets = $derived(assetList.filter((a) => a.status === 'failed').length);
	const checksPassed = $derived(checks.filter((c) => c.status === 'passed').length);
	const failedChecks = $derived(checks.filter((c) => c.status === 'failed'));
	const latestRun = $derived(groupList.map((g) => g.run_at).filter(Boolean).sort().at(-1));

	// tables
	const runsTable = $derived({
		columns: ['job', 'status', 'started', 'took', 'snapshot', 'run'],
		rows: objects(data.runs).map((r) => [r.job, r.status, when(r.started_at ?? r.created_at), duration(r.seconds), r.snapshot ?? '', r.run_id.slice(0, 8)])
	});
	const failedTable = $derived({
		columns: ['asset', 'check', 'failed_rows', 'at'],
		rows: failedChecks.map((c) => [c.asset, c.check, c.failed_rows, when(c.at)])
	});
	const sourcesTable = $derived({
		columns: ['title', 'job', 'assets', 'run_status', 'run_at', 'took'],
		rows: groupList.map((g) => [g.title, g.job, g.assets, g.run_status ?? 'never run', when(g.run_at), duration(g.run_seconds)])
	});
</script>

<PageTitle />

<p class="lede">
	<strong>Dagster’s lineage view and the dbt catalog, as a static page.</strong> Every asset the data lab’s Dagster knows about, from the raw files
	cached in S3 through the dbt models in DuckDB (parquet in S3) and the parquet marts to the JSON these pages draw, with what each one
	reads, when it was last materialized and whether its checks passed. No Dagster server behind it: a script exports the
	graph and its state to JSON, and the page draws them.
</p>
<p class="as-of">
	As of the last export, <strong>{when(meta.exported_at)} UTC</strong> (Dagster {meta.dagster_version}){#if !meta.with_instance},
		without run history{/if}.
</p>

<div class="row kpis">
	<BigValue title="Assets" value={meta.assets} />
	<BigValue title="Dependencies" value={meta.edges} />
	<BigValue title="Materialized" value={materialized / Math.max(1, meta.assets)} fmt="pct0" />
	<BigValue title="Checks passing" value={checksPassed} suffix={` / ${checks.length}`} />
</div>

<h2 id="data-status">Data status</h2>
<p>
	{groupList.length} groups, one per source, each the four layers of a pipeline: raw, lake, curated and page data. Open a
	group to see its assets, click an asset for its details and its whole lineage, upstream and downstream.
</p>

<div class="toolbar">
	<Dropdown label="Source" options={sourceOptions} bind:value={source} />
	{#if source === ALL}
		<div class="buttons">
			<button type="button" onclick={() => (expanded = groupList.map((g) => g.group))}>Expand all</button>
			<button type="button" onclick={() => (expanded = [])}>Collapse all</button>
		</div>
	{/if}
	<div class="legend" aria-label="Layers">
		<span class="swatch raw"></span>Raw <span class="swatch lake"></span>Lake <span class="swatch curated"></span>Curated
		<span class="swatch page"></span>Page data
	</div>
</div>

<div class="graph-area" id="data-status-graph" class:with-details={!!selected}>
	<LineageGraph bind:aspect {layout} {assets} {groups} {groupAssets} {lineage} {selected} onselect={select} ontoggle={toggle} />
	{#if selected && assets.get(selected)}
		{@const a = /** @type {Record<string, any>} */ (assets.get(selected))}
		<AssetDetails
			asset={a}
			group={groups.get(a.group)}
			checks={checks.filter((c) => c.asset === a.id)}
			downstream={down.get(a.id) ?? []}
			entry={catalogById.get(a.id)}
			onselect={select}
			oncatalog={(id) => catalog?.reveal(id)}
		/>
	{/if}
</div>

<h2 id="data-catalog">Data catalog</h2>
<p>
	Every definition in the dbt project, from its manifest: {meta.catalog_models} models, {meta.catalog_sources} sources,
	{meta.catalog_tests} tests and {meta.catalog_macros} macros, grouped by source like the data status. Search by name, column
	or description, as you type, with prefixes and small typos forgiven; <kbd>⌘K</kbd> or <kbd>/</kbd> opens the quick search
	from anywhere on the page. Open a definition for its columns, its tests and their latest results, what it reads and what
	reads it, and its SQL.
</p>
<Catalog bind:this={catalog} entries={catalogEntries} title={groupTitle} checks={checkByName} onshow={showInLineage} />

<h2>Sources</h2>
<p>Each source’s job and its last run{latestRun ? `; the latest finished ${when(latestRun)} UTC` : ''}.</p>
<div class="panel">
	<DataTable
		name="data-observability-sources"
		table={sourcesTable}
		columns={[
			{ key: 'title', label: 'Source' },
			{ key: 'job', label: 'Job' },
			{ key: 'assets', label: 'Assets', fmt: 'num0' },
			{ key: 'run_status', label: 'Last run' },
			{ key: 'run_at', label: 'Started (UTC)' },
			{ key: 'took', label: 'Took' }
		]}
		rows={Infinity}
	/>
</div>

<h2>Failing checks</h2>
{#if failedChecks.length || failedAssets}
	<p>
		The checks are the dbt tests, which Dagster runs with each model.
		{failedChecks.length} failed on its latest run{failedAssets ? `, and ${failedAssets} assets failed to materialize` : ''}.
	</p>
	{#if failedChecks.length}
		<div class="panel">
			<DataTable
				name="data-observability-failing-checks"
				table={failedTable}
				columns={[
					{ key: 'asset', label: 'Asset' },
					{ key: 'check', label: 'Check', wrap: true },
					{ key: 'failed_rows', label: 'Failing rows', fmt: 'num0' },
					{ key: 'at', label: 'At (UTC)' }
				]}
				rows={Infinity}
			/>
		</div>
	{/if}
{:else}
	<p>None: every check passed on its latest run.</p>
{/if}

<h2>Runs</h2>
<p>The latest {runsTable.rows.length} runs, across jobs.</p>
<div class="panel">
	<DataTable
		name="data-observability-runs"
		table={runsTable}
		columns={[
			{ key: 'job', label: 'Job' },
			{ key: 'status', label: 'Status' },
			{ key: 'started', label: 'Started (UTC)' },
			{ key: 'took', label: 'Took' },
			{ key: 'snapshot', label: 'Snapshot' },
			{ key: 'run', label: 'Run' }
		]}
		rows={10}
		search
	/>
</div>

<h2>How it’s built</h2>
<p>
	<code>dagster/data_lab_dagster/observability.py</code> loads the same Dagster definitions the jobs run, reads each asset’s
	key, group, kinds and upstream assets from them, and the latest materializations, check results and runs from the Dagster
	instance (its run history in Postgres). The catalog comes from the dbt manifest (<code>npm run dbt:parse</code>): each
	definition’s description, columns and dependencies, and its source by its folder; the page indexes it in the browser with
	<a href="https://github.com/lucaong/minisearch" target="_blank" rel="noopener">MiniSearch</a>. It writes them as JSON tables, published to R2 with the other pages’ data, so the
	page is a snapshot: <code>npm run observability</code>, then <code>npm run publish -- data-observability</code> and a deploy
	refresh it.
</p>
<p>
	Dagster is open source, so the graph is drawn the way its own UI draws it: the layout (dagre, left to right, groups as
	boxes with a title bar, a collapsed group as one card) and the asset cards are ported from Dagster’s
	<a href="https://github.com/dagster-io/dagster/tree/master/js_modules/ui-core/src/asset-graph" target="_blank" rel="noopener"
		>asset graph</a
	>, under its Apache 2.0 licence. What needs a running Dagster stays out: launching runs, live status and logs.
</p>

<style>
	.lede {
		max-width: 48rem;
	}
	.as-of {
		color: var(--muted);
		font-size: 0.875rem;
	}
	.kpis {
		margin: 1rem 0 0.5rem;
	}
	.toolbar {
		display: flex;
		flex-wrap: wrap;
		align-items: end;
		gap: 0.75rem 1.25rem;
		margin: 0.75rem 0;
	}
	.buttons {
		display: flex;
		gap: 0.4rem;
	}
	.buttons button {
		font: inherit;
		font-size: 0.875rem;
		padding: 0.35rem 0.7rem;
		border: 1px solid var(--border);
		border-radius: 6px;
		background: var(--surface);
		color: var(--text);
		cursor: pointer;
	}
	.buttons button:hover {
		border-color: var(--muted);
	}
	.legend {
		display: flex;
		align-items: center;
		gap: 0.35rem;
		margin-left: auto;
		font-size: 0.8125rem;
		color: var(--muted);
	}
	.swatch {
		width: 0.8rem;
		height: 0.8rem;
		border-radius: 3px;
		margin-left: 0.4rem;
		border: 1px solid var(--border);
	}
	.swatch.raw {
		background: color-mix(in srgb, #8a8f98 40%, var(--surface));
	}
	.swatch.lake {
		background: color-mix(in srgb, #4f7cff 36%, var(--surface));
	}
	.swatch.curated {
		background: color-mix(in srgb, #2aa198 40%, var(--surface));
	}
	.swatch.page {
		background: color-mix(in srgb, var(--accent) 40%, var(--surface));
	}
	kbd {
		font: 0.75rem ui-monospace, monospace;
		padding: 0 0.3rem;
		border: 1px solid var(--border);
		border-radius: 4px;
	}
	.graph-area {
		scroll-margin-top: 5rem;
		display: grid;
		gap: 0.75rem;
	}
	@media (min-width: 60rem) {
		.graph-area.with-details {
			grid-template-columns: minmax(0, 1fr) 22rem;
		}
	}
</style>
