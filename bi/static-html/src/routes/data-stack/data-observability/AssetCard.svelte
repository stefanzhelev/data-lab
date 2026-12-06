<!--
	An asset's card in the lineage graph, as Dagster draws it (js_modules/ui-core/src/asset-graph/AssetNode.tsx,
	AssetNodeStatusContent.tsx, graph/KindTags.tsx; Apache License 2.0): the name after a table icon (a
	dashed one for an asset Dagster only observes), then one row per facet: Description, Latest event,
	Asset checks, Partitions, Automation and Status, and under the card its kinds as tags with the tools'
	icons. A row with nothing to show has a dash, as in Dagster.
	The icons are Dagster's: icon-svgs/asset.svg, source_asset.svg, automation.svg, schedule.svg and
	sensor.svg drawn inline below, and the kind tags' logos in kinds/ (graph/kindtag-images/).
	Times are absolute, in UTC: the page is a snapshot, so "2 hours ago" would go stale.
-->
<script>
	import { when } from './format.js';
	import dbt from './kinds/tool-dbt-color.svg?raw';
	import duckdb from './kinds/tool-duckdb-color.svg?raw';
	import parquet from './kinds/tool-parquet-color.svg?raw';
	import s3 from './kinds/tool-s3-color.svg?raw';
	import json from './kinds/json.svg?raw';

	/** @type {{a: Record<string, any>}} */
	let { a } = $props();

	// graph/OpTags.tsx: KNOWN_TAGS, the kinds this lab's assets have
	/** @type {Record<string, {label: string, icon: string}>} */
	const KINDS = {
		dbt: { label: 'dbt', icon: dbt },
		duckdb: { label: 'DuckDB', icon: duckdb },
		parquet: { label: 'Parquet', icon: parquet },
		s3: { label: 'S3', icon: s3 },
		json: { label: 'json', icon: json }
	};
	/** An inline logo, sized by its tag (the files carry their own width and height). @param {string} svg */
	const logo = (svg) =>
		svg.replace(/<svg\b[^>]*>/, (tag) => tag.replace(/\s(width|height|style|class)="[^"]*"/g, '').replace('<svg', '<svg width="14" height="14"'));

	const name = $derived(a.id.split('/').at(-1));
	const STATUS = { materialized: 'Materialized', failed: 'Failed', never: 'Never materialized' };
	const automated = $derived(a.automation_condition || a.schedules.length || a.sensors.length);
	const filled = $derived(
		a.partitioned && a.partitions_total ? Math.floor(((a.partitions_materialized ?? 0) / a.partitions_total) * 100) : null
	);
</script>

<div class="box layer-{a.layer}" class:source={!a.materializable}>
	<div class="name" title={a.id}>
		<svg class="icon" viewBox="0 0 20 20" aria-hidden="true">
			{#if a.materializable}
				<!-- icon-svgs/asset.svg -->
				<path
					d="M3.2 17.8c-.55 0-1-.45-1-1V3.19c0-.55.45-1 1-1h13.6c.56 0 1 .45 1 1v13.6c0 .56-.44 1-1 1H3.2Zm.65-10.86h12.3V3.85H3.85v3.09Zm4.52 4.6h3.25V8.19H8.37v3.35Zm0 4.6h3.25v-3.35H8.37v3.35Zm-4.52-4.6h3.27V8.19H3.85v3.35Zm9.02 0h3.27V8.19h-3.27v3.35Zm-9.02 4.6h3.27v-3.35H3.85v3.35Zm9.02 0h3.27v-3.35h-3.27v3.35Z"
				/>
			{:else}
				<!-- icon-svgs/source_asset.svg, drawn as the table's dashed outline -->
				<rect x="3" y="3" width="14" height="14" rx="1" fill="none" stroke="currentColor" stroke-width="1.6" stroke-dasharray="2.5 2" />
			{/if}
		</svg>
		<span class="text">{name}</span>
	</div>

	<div class="row description" title={a.description}>{a.description.split('\n')[0] || 'No description'}</div>

	<div class="row">
		<span class="label">Latest event</span>
		{#if a.latest_event_at}<span title="{a.latest_event} at {a.latest_event_at}">{when(a.latest_event_at)}</span>
		{:else}<span class="none">–</span>{/if}
	</div>

	<div class="row">
		<span class="label">Asset checks</span>
		{#if a.checks_total}
			<span class="checks" title="{a.checks_passed} passed, {a.checks_failed} failed of {a.checks_total}">
				{#if a.checks_passed}<span class="ok">✓ {a.checks_passed}</span>{/if}
				{#if a.checks_failed}<span class="bad">✕ {a.checks_failed}</span>{/if}
				{#if a.checks_total - a.checks_passed - a.checks_failed > 0}<span class="none">○ {a.checks_total - a.checks_passed - a.checks_failed}</span>{/if}
			</span>
		{:else}<span class="none">–</span>{/if}
	</div>

	<div class="row">
		<span class="label">Partitions</span>
		{#if filled != null}<span>{filled}% filled</span>
		{:else}<span class="none">–</span>{/if}
	</div>

	<div class="row">
		<span class="label">Automation</span>
		{#if automated}
			<span class="automation">
				{#if a.sensors.length}
					<svg class="icon" class:on={a.sensors.some((/** @type {any[]} */ s) => s[1])} viewBox="0 0 20 20" aria-label="Sensor">
						<title>{a.sensors.map((/** @type {any[]} */ s) => s[0]).join(', ')}</title>
						<!-- icon-svgs/sensor.svg -->
						<path
							d="M6.47 13.53A4.96 4.96 0 0 1 5 10c0-1.38.56-2.63 1.47-3.53l1.18 1.18A3.3 3.3 0 0 0 6.67 10c0 .92.37 1.75.97 2.36l-1.17 1.17Zm7.06 0A4.96 4.96 0 0 0 15 10c0-1.38-.56-2.63-1.47-3.53l-1.18 1.18c.61.6.98 1.43.98 2.35 0 .92-.37 1.75-.97 2.36l1.17 1.17ZM10 8.33a1.67 1.67 0 1 0 0 3.34 1.67 1.67 0 0 0 0-3.34ZM16.67 10a6.64 6.64 0 0 1-1.96 4.71l1.18 1.18A8.3 8.3 0 0 0 18.33 10a8.3 8.3 0 0 0-2.44-5.89l-1.18 1.18A6.64 6.64 0 0 1 16.67 10ZM5.29 5.29 4.11 4.11A8.3 8.3 0 0 0 1.67 10c0 2.3.93 4.38 2.44 5.89l1.18-1.18A6.64 6.64 0 0 1 3.33 10c0-1.84.75-3.51 1.96-4.71Z"
						/>
					</svg>
				{/if}
				{#if a.schedules.length}
					<svg class="icon" class:on={a.schedules.some((/** @type {any[]} */ s) => s[1])} viewBox="0 0 20 20" aria-label="Schedule">
						<title>{a.schedules.map((/** @type {any[]} */ s) => s[0]).join(', ')}</title>
						<!-- icon-svgs/schedule.svg -->
						<path
							d="M9.99 1.67a8.33 8.33 0 1 0 .01 16.66 8.33 8.33 0 0 0-.01-16.66Zm.01 15A6.67 6.67 0 1 1 10 3.33a6.67 6.67 0 0 1 0 13.34Zm.42-10.84H9.17v5l4.37 2.63.63-1.03-3.75-2.22V5.83Z"
						/>
					</svg>
				{/if}
				{#if a.automation_condition}
					<svg class="icon" viewBox="0 0 20 20" aria-label="Automation condition">
						<title>{a.automation_condition}</title>
						<!-- icon-svgs/automation.svg -->
						<path
							d="M10.02 18a8.6 8.6 0 0 1-3.69-.9 8.4 8.4 0 0 1-2.87-2.53v1.97H2v-4.37h4.37v1.46H4.59a6.98 6.98 0 0 0 5.43 2.92 6.94 6.94 0 0 0 6.2-4.4l1.41.33A8.48 8.48 0 0 1 10.02 18ZM2.04 9.25a8.3 8.3 0 0 1 1.84-4.41l1.04 1.04a6.8 6.8 0 0 0-1.4 3.37H2.04Zm3.9-4.39L4.9 3.82A7.88 7.88 0 0 1 9.29 2v1.46a6.48 6.48 0 0 0-3.35 1.4Zm8.18 0a6.48 6.48 0 0 0-3.37-1.4V2a8.1 8.1 0 0 1 4.41 1.82l-1.04 1.04Zm2.42 4.39a6.8 6.8 0 0 0-1.4-3.37l1.04-1.04A8.3 8.3 0 0 1 18 9.25h-1.46Z"
						/>
						<path d="M8.71 11.29 10 14l1.29-2.71L14 10l-2.71-1.29L10 6 8.71 8.71 6 10l2.71 1.29Z" />
					</svg>
				{/if}
			</span>
		{:else}<span class="none">–</span>{/if}
	</div>

	<div class="row status {a.status}">
		<span class="state">
			<svg class="icon" viewBox="0 0 20 20" aria-hidden="true">
				{#if a.status === 'materialized'}
					<circle cx="10" cy="10" r="7.5" /><path d="m6.5 10.2 2.4 2.4 4.6-4.8" fill="none" stroke="var(--surface)" stroke-width="1.8" />
				{:else if a.status === 'failed'}
					<circle cx="10" cy="10" r="7.5" /><path d="m7.2 7.2 5.6 5.6m0-5.6-5.6 5.6" stroke="var(--surface)" stroke-width="1.8" />
				{:else}
					<circle cx="10" cy="10" r="6.7" fill="none" stroke="currentColor" stroke-width="1.6" stroke-dasharray="2.4 2" />
				{/if}
			</svg>
			{STATUS[/** @type {keyof typeof STATUS} */ (a.status)]}
		</span>
		<span>{a.status === 'failed' ? when(a.failed_at) : ''}</span>
	</div>
</div>

<div class="kinds">
	{#each a.kinds as kind (kind)}
		<span class="kind">
			{#if KINDS[kind]}<span class="logo" aria-hidden="true">{@html logo(KINDS[kind].icon)}</span>{/if}
			{KINDS[kind]?.label ?? kind}
		</span>
	{/each}
</div>

<style>
	/* AssetNode.module.css */
	.box {
		background: var(--surface);
		border: 2px solid var(--node-border);
		border-radius: 10px;
		margin: 3px 0 0;
		transition: scale 150ms linear;
		overflow: hidden;
	}
	.box.source {
		border-style: dashed;
	}
	:global(.asset:hover) .box {
		box-shadow: 0 1px 4px rgb(0 0 0 / 0.25);
		scale: 1.03;
	}
	:global(.asset.selected) .box {
		border-color: var(--lit);
		outline: 2px solid var(--lit);
	}
	:global(.asset:focus-visible) .box {
		outline: 2px solid var(--lit);
	}
	.name {
		display: flex;
		align-items: center;
		gap: 5px;
		padding: 3px 0 3px 6px;
		font: 600 14px/20px ui-monospace, monospace;
		background: var(--layer);
	}
	.name .text {
		white-space: nowrap;
		overflow: hidden;
		text-overflow: ellipsis;
	}
	.icon {
		flex: none;
		width: 16px;
		height: 16px;
		fill: currentColor;
	}
	.name .icon {
		color: var(--muted);
	}
	.layer-raw {
		--layer: color-mix(in srgb, #8a8f98 22%, var(--surface));
	}
	.layer-lake {
		--layer: color-mix(in srgb, #4f7cff 18%, var(--surface));
	}
	.layer-curated {
		--layer: color-mix(in srgb, #2aa198 20%, var(--surface));
	}
	.layer-page {
		--layer: color-mix(in srgb, var(--accent) 20%, var(--surface));
	}
	.layer-other {
		--layer: color-mix(in srgb, var(--text) 8%, var(--surface));
	}
	.row {
		display: flex;
		justify-content: space-between;
		align-items: center;
		gap: 6px;
		height: 24px;
		padding: 0 8px;
		font-size: 12px;
		line-height: 12px;
		white-space: nowrap;
		border-top: 1px solid var(--border);
	}
	.description {
		display: block;
		line-height: 23px;
		overflow: hidden;
		text-overflow: ellipsis;
	}
	.label,
	.none {
		color: var(--muted);
	}
	.checks,
	.automation,
	.state {
		display: inline-flex;
		align-items: center;
		gap: 6px;
	}
	.ok {
		color: var(--good);
	}
	.bad {
		color: var(--critical);
	}
	.automation .icon {
		color: var(--muted);
	}
	.automation .icon.on {
		color: var(--good);
	}
	.status.materialized {
		background: color-mix(in srgb, var(--good) 14%, var(--surface));
		color: var(--good);
	}
	.status.failed {
		background: color-mix(in srgb, var(--critical) 14%, var(--surface));
		color: var(--critical);
	}
	.status.never {
		color: var(--muted);
	}

	/* graph/KindTags.tsx: the kinds under the card, right-aligned */
	.kinds {
		display: flex;
		flex-direction: row-reverse;
		gap: 6px;
		margin-top: 5px;
	}
	.kind {
		display: inline-flex;
		align-items: center;
		gap: 4px;
		font-size: 11px;
		line-height: 16px;
		padding: 1px 7px 1px 5px;
		border-radius: 8px;
		background: color-mix(in srgb, var(--text) 9%, var(--surface));
		color: var(--text);
	}
	.logo {
		display: inline-flex;
		width: 14px;
		height: 14px;
	}
	.logo :global(svg) {
		width: 14px;
		height: 14px;
	}

	/* zoomed far out: names only (Dagster's "minimal" nodes) */
	:global(.minimal) .box {
		height: calc(100% - 8px);
		display: flex;
		align-items: center;
		justify-content: center;
		border-width: 4px;
		border-radius: 16px;
		background: var(--layer);
	}
	:global(.minimal) .name {
		font-size: 24px;
		line-height: 1.2;
		background: none;
		padding: 0 12px;
	}
	:global(.minimal) .name .icon {
		display: none;
	}
	:global(.minimal) .name .text {
		white-space: normal;
		overflow-wrap: anywhere;
		text-align: center;
		display: -webkit-box;
		-webkit-line-clamp: 2;
		line-clamp: 2;
		-webkit-box-orient: vertical;
	}
	:global(.minimal) .row,
	:global(.minimal) .kinds {
		display: none;
	}
</style>
