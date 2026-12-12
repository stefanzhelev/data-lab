<!--
	The Data Status and Data Catalog sections at the bottom of a dashboard: the Data Observability page's
	lineage graph and dbt catalog, with only the Dagster groups the dashboard's charts come from (its
	card's `groups`, sliced by pipeline.js at build time). The root layout adds them after the page, and the
	lines under the title (PageMeta.svelte) link to them.
-->
<script>
	import { link } from '#lib/cards.js';
	import BigValue from '#lib/BigValue.svelte';
	import { objects } from '#lib/data.js';
	import AssetDetails from './AssetDetails.svelte';
	import Catalog from './Catalog.svelte';
	import LineageGraph from './LineageGraph.svelte';
	import { duration, when } from './format.js';
	import { groupId, layoutAssetGraph, lineageOf } from './graph-layout.js';

	/** @type {{pipeline: import('./pipeline.js').Pipeline}} */
	let { pipeline } = $props();

	const detail = $derived(/** @type {NonNullable<import('./pipeline.js').Pipeline['detail']>} */ (pipeline.detail));
	const sum = $derived(pipeline.summary);
	const assetList = $derived(/** @type {import('./graph-layout.js').Asset[]} */ (objects(detail.assets)));
	const assets = $derived(new Map(assetList.map((a) => [a.id, a])));
	const groupList = $derived(objects(detail.groups));
	const groups = $derived(new Map(groupList.map((g) => [g.group, g])));
	const checks = $derived(objects(detail.checks));
	const checkByName = $derived(new Map(checks.map((c) => [c.check, c])));
	const catalogEntries = $derived(/** @type {import('./catalog-search.js').Entry[]} */ (objects(detail.catalog)));
	const catalogById = $derived(new Map(catalogEntries.map((e) => [e.id, e])));
	/** @param {string} group */
	const groupTitle = (group) => groups.get(group)?.title ?? group.replace(/_/g, ' ');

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

	// with more than one group, each is a box, open to start with
	/** @type {string[] | null} */
	let toggled = $state(null);
	const expanded = $derived(toggled ?? groupList.map((g) => g.group));
	let aspect = $state(1.7);
	const layout = $derived(layoutAssetGraph(assetList, new Set(expanded), aspect));

	/** @type {string | null} */
	let selected = $state(null);
	const lineage = $derived.by(() => {
		if (!selected) return null;
		const ids = lineageOf(selected, up, down);
		for (const id of [...ids]) ids.add(groupId(assets.get(id)?.group ?? ''));
		return ids;
	});
	/** @param {string | null} id */
	function select(id) {
		selected = id;
		const a = id ? assets.get(id) : null;
		if (a && !expanded.includes(a.group)) toggled = [...expanded, a.group];
	}
	/** @param {string} group */
	const toggle = (group) => (toggled = expanded.includes(group) ? expanded.filter((g) => g !== group) : [...expanded, group]);
	/** Show an asset in the lineage graph, from the catalog. @param {string} id */
	function showInLineage(id) {
		select(id);
		document.getElementById('data-status-graph')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
	}
	/** @type {Catalog | undefined} */
	let catalog = $state();

	const materialized = $derived(assetList.filter((a) => a.status === 'materialized').length);
	const failedChecks = $derived(checks.filter((c) => c.status === 'failed'));
	const failedAssets = $derived(assetList.filter((a) => a.status === 'failed'));
	/** "Our World in Data energy", "A and B", "A, B and C" @param {string[]} names */
	const list = (names) => (names.length < 2 ? names.join('') : `${names.slice(0, -1).join(', ')} and ${names.at(-1)}`);
</script>

<h2 id="data-status">Data Status</h2>
<p>
	The data behind these charts in the data lab’s Dagster: the {groupList.length === 1 ? 'pipeline' : 'pipelines'} of
	{list(sum.groups)}, from the raw files through the dbt models and marts to the JSON this page draws.
	{#each groupList as g (g.group)}
		{#if g.run_at}
			<code>{g.job}</code> last ran {when(g.run_at)} UTC{g.run_seconds != null ? ` in ${duration(g.run_seconds)}` : ''}, {g.run_status ===
			'success'
				? 'successfully'
				: g.run_status}.
		{:else}
			<code>{g.job}</code> has not run.
		{/if}
	{/each}
	Click an asset for its details and lineage; the
	<a href={link('/data-stack/data-observability-and-catalog/')}>Data Observability And Catalog</a> page has every source.
</p>

<div class="row kpis">
	<BigValue title="Assets" value={sum.assets} />
	<BigValue title="Materialized" value={materialized / Math.max(1, sum.assets)} fmt="pct0" />
	<BigValue title="Checks passing" value={sum.checks_passed} suffix={` / ${sum.checks_total}`} />
</div>

{#if failedChecks.length || failedAssets.length}
	<p class="failing">
		{#if failedAssets.length}{failedAssets.length} {failedAssets.length === 1 ? 'asset' : 'assets'} failed to materialize.{/if}
		{#if failedChecks.length}
			Failing on their latest run:
			{#each failedChecks as c, i (c.check)}<code>{c.check}</code>{c.failed_rows != null ? ` (${c.failed_rows} rows)` : ''}{i < failedChecks.length - 1
					? ', '
					: '.'}{/each}
		{/if}
	</p>
{/if}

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

<h2 id="data-catalog">Data Catalog</h2>
<p>
	The {list(sum.groups)} definitions in the dbt project: {sum.model} models, {sum.source} sources, {sum.test} tests and
	{sum.macro} macros. Search by name, column or description; open a definition for its columns, its tests and their latest
	results, what it reads and what reads it, and its SQL.
</p>
<Catalog bind:this={catalog} entries={catalogEntries} title={groupTitle} checks={checkByName} onshow={showInLineage} />

<style>
	.kpis {
		margin: 1rem 0 0.5rem;
	}
	.failing {
		color: #dc4c4c;
		font-size: 0.875rem;
	}
	.graph-area {
		scroll-margin-top: 5rem;
		display: grid;
		gap: 0.75rem;
		margin-top: 0.75rem;
	}
	@media (min-width: 60rem) {
		.graph-area.with-details {
			grid-template-columns: minmax(0, 1fr) 22rem;
		}
	}
</style>
