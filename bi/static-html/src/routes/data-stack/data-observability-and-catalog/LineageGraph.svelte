<!--
	The lineage graph, drawn like Dagster's asset graph (js_modules/ui-core/src/asset-graph/: AssetNode,
	AssetEdges, ExpandedGroupNode, CollapsedGroupNode; Apache License 2.0): an asset is a card with its
	name, description, status, checks and kinds; a group is a titled box around its assets, or, collapsed,
	one card standing in for them. Positions come from graph-layout.js.

	Drag to pan; Ctrl/⌘ + scroll or pinch to zoom (plain scrolling scrolls the page); the buttons zoom
	and fit. Hovering an asset lights up its edges, clicking it selects it and its whole lineage, clicking a
	group's title collapses or expands it. Zoomed far out, assets show only their names, as in Dagster.
-->
<script>
	import { untrack } from 'svelte';
	import { ASSET_NODE_WIDTH, edgePath } from './graph-layout.js';
	import { when } from './format.js';
	import AssetCard from './AssetCard.svelte';

	/**
	 * @type {{
	 *   layout: import('./graph-layout.js').Layout,
	 *   assets: Map<string, Record<string, any>>,
	 *   groups: Map<string, Record<string, any>>,
	 *   groupAssets: Map<string, Record<string, any>[]>,
	 *   lineage: Set<string> | null,
	 *   selected: string | null,
	 *   onselect: (id: string | null) => void,
	 *   ontoggle: (group: string) => void,
	 *   aspect?: number
	 * }}
	 */
	let { layout, assets, groups, groupAssets, lineage, selected, onselect, ontoggle, aspect = $bindable(1.7) } = $props();

	/** @type {HTMLDivElement | undefined} */
	let viewport = $state();
	let width = $state(1100);
	let height = $state(640);
	let tx = $state(0);
	let ty = $state(0);
	let k = $state(0.5);
	/** @type {string | null} */
	let hovered = $state(null);

	const MIN = 0.05;
	const MAX = 1.5;
	const minimal = $derived(k < 0.35);
	// the viewport's shape, for packing the groups (rounded, so small resizes don't re-lay it out)
	$effect(() => {
		const next = Math.round((width / Math.max(1, height)) * 4) / 4;
		if (next !== untrack(() => aspect)) aspect = next;
	});

	/** Zoom to show the whole graph (at most at 100%), centred. */
	function fit() {
		const scale = Math.min(1, (width - 32) / layout.width, (height - 32) / layout.height);
		k = Math.max(MIN, scale);
		tx = (width - layout.width * k) / 2;
		ty = (height - layout.height * k) / 2;
	}
	// refit when the graph changes (a source picked, a group toggled) and once the size is known
	$effect(() => {
		void layout;
		void width;
		untrack(fit);
	});

	/** Zoom by a factor around a point of the viewport. @param {number} factor @param {number} [cx] @param {number} [cy] */
	function zoom(factor, cx = width / 2, cy = height / 2) {
		const next = Math.min(MAX, Math.max(MIN, k * factor));
		tx = cx - ((cx - tx) * next) / k;
		ty = cy - ((cy - ty) * next) / k;
		k = next;
	}

	/** @param {WheelEvent} e */
	function onwheel(e) {
		if (!e.ctrlKey && !e.metaKey) return; // let the page scroll
		e.preventDefault();
		const r = /** @type {HTMLDivElement} */ (viewport).getBoundingClientRect();
		zoom(Math.exp(-e.deltaY * 0.01), e.clientX - r.left, e.clientY - r.top);
	}

	// panning: a drag anywhere; a press that doesn't move is a click
	/** @type {{x: number, y: number, tx: number, ty: number, moved: boolean} | null} */
	let drag = null;
	/** @param {PointerEvent} e */
	function onpointerdown(e) {
		if (e.button !== 0) return;
		drag = { x: e.clientX, y: e.clientY, tx, ty, moved: false };
	}
	/** @param {PointerEvent} e */
	function onpointermove(e) {
		if (!drag) return;
		const dx = e.clientX - drag.x;
		const dy = e.clientY - drag.y;
		if (!drag.moved && Math.hypot(dx, dy) < 4) return;
		if (!drag.moved) /** @type {HTMLDivElement} */ (viewport).setPointerCapture(e.pointerId);
		drag.moved = true;
		tx = drag.tx + dx;
		ty = drag.ty + dy;
	}
	let suppressClick = false;
	function onpointerup() {
		suppressClick = !!drag?.moved;
		drag = null;
	}
	/** A click that wasn't the end of a drag. @param {() => void} fn */
	const click = (fn) => () => {
		if (suppressClick) return;
		fn();
	};
	/** @param {() => void} fn */
	const key = (fn) => (/** @type {KeyboardEvent} */ e) => {
		if (e.key === 'Enter' || e.key === ' ') {
			e.preventDefault();
			fn();
		}
	};

	// which edges light up: those of the hovered asset, and those inside the selection's lineage
	const lit = $derived.by(() => {
		/** @type {Set<number>} */
		const s = new Set();
		layout.edges.forEach((e, i) => {
			if (hovered && (e.fromId === hovered || e.toId === hovered)) s.add(i);
			else if (lineage && lineage.has(e.fromId) && lineage.has(e.toId)) s.add(i);
		});
		return s;
	});
	const dim = (/** @type {string} */ id) => !!lineage && !lineage.has(id);

	/** A collapsed group's summary: assets by status, its checks, its job's last run. @param {string} group */
	function summary(group) {
		const list = groupAssets.get(group) ?? [];
		const count = (/** @type {string} */ s) => list.filter((a) => a.status === s).length;
		return {
			materialized: count('materialized'),
			failed: count('failed'),
			never: count('never'),
			checksFailed: list.reduce((n, a) => n + a.checks_failed, 0),
			checks: list.reduce((n, a) => n + a.checks_total, 0)
		};
	}
</script>

<div
	class="viewport"
	class:minimal
	bind:this={viewport}
	bind:clientWidth={width}
	bind:clientHeight={height}
	{onwheel}
	{onpointerdown}
	{onpointermove}
	{onpointerup}
	onpointercancel={onpointerup}
	onclick={click(() => onselect(null))}
	role="presentation"
>
	<div class="canvas" style:width="{layout.width}px" style:height="{layout.height}px" style:transform="translate({tx}px, {ty}px) scale({k})">
		<!-- expanded groups: a title bar and an outline, under everything else -->
		{#each Object.values(layout.groups).filter((g) => g.expanded) as g (g.id)}
			{@const info = groups.get(g.group)}
			<div class="group-outline" style:left="{g.bounds.x}px" style:top="{g.bounds.y}px" style:width="{g.bounds.width}px" style:height="{g.bounds.height}px"></div>
			<div
				class="group-header"
				role="button"
				tabindex="0"
				title="Collapse"
				style:left="{g.bounds.x}px"
				style:top="{g.bounds.y}px"
				style:width="{g.bounds.width}px"
				onclick={(e) => {
					e.stopPropagation();
					click(() => ontoggle(g.group))();
				}}
				onkeydown={key(() => ontoggle(g.group))}
				onpointerenter={() => (hovered = null)}
			>
				<span class="group-name">{info?.title ?? g.group}</span>
				<span class="group-sub">{info?.job ?? ''} · {info?.assets ?? ''} assets</span>
				<span class="fold" aria-hidden="true">⌃</span>
			</div>
		{/each}

		<svg class="edges" width={layout.width} height={layout.height} aria-hidden="true">
			<defs>
				<marker id="arrow" viewBox="0 0 8 10" refX="1" refY="5" markerUnits="strokeWidth" markerWidth="4" orient="auto">
					<path d="M 0 0 L 8 5 L 0 10 z" class="arrow" />
				</marker>
				<marker id="arrow-lit" viewBox="0 0 8 10" refX="1" refY="5" markerUnits="strokeWidth" markerWidth="4" orient="auto">
					<path d="M 0 0 L 8 5 L 0 10 z" class="arrow lit" />
				</marker>
			</defs>
			{#each layout.edges as e, i (i)}
				{#if !lit.has(i)}<path d={edgePath(e)} class="edge" class:faded={!!lineage} marker-end="url(#arrow)" />{/if}
			{/each}
			<!-- the lit edges last, on top -->
			{#each layout.edges as e, i (i)}
				{#if lit.has(i)}<path d={edgePath(e)} class="edge lit" marker-end="url(#arrow-lit)" />{/if}
			{/each}
		</svg>

		<!-- collapsed groups: one card each -->
		{#each Object.values(layout.groups).filter((g) => !g.expanded) as g (g.id)}
			{@const info = groups.get(g.group)}
			{@const s = summary(g.group)}
			<div
				class="collapsed"
				class:dimmed={dim(g.id)}
				role="button"
				tabindex="0"
				title="Expand"
				style:left="{g.bounds.x}px"
				style:top="{g.bounds.y}px"
				style:width="{g.bounds.width}px"
				style:height="{g.bounds.height}px"
				onclick={(e) => {
					e.stopPropagation();
					click(() => ontoggle(g.group))();
				}}
				onkeydown={key(() => ontoggle(g.group))}
			>
				<div class="collapsed-title"><span>{info?.title ?? g.group}</span><span class="fold" aria-hidden="true">⌄</span></div>
				<div class="collapsed-row">
					<span>{info?.assets} assets</span>
					<span class="counts">
						{#if s.materialized}<span class="dot ok"></span>{s.materialized}{/if}
						{#if s.failed}<span class="dot bad"></span>{s.failed}{/if}
						{#if s.never}<span class="dot none"></span>{s.never}{/if}
					</span>
				</div>
				<div class="collapsed-row">
					<span class="muted">{info?.run_at ? `Last run ${when(info.run_at)}` : 'Never run'}</span>
					{#if s.checks}<span class:bad-text={s.checksFailed > 0}>{s.checks - s.checksFailed}/{s.checks} checks</span>{/if}
				</div>
			</div>
		{/each}

		<!-- assets -->
		{#each Object.values(layout.nodes) as n (n.id)}
			{@const a = assets.get(n.id)}
			{#if a}
				<div
					class="asset"
					class:dimmed={dim(n.id)}
					class:selected={selected === n.id}
					role="button"
					tabindex="0"
					aria-pressed={selected === n.id}
					style:left="{n.bounds.x}px"
					style:top="{n.bounds.y}px"
					style:width="{ASSET_NODE_WIDTH}px"
					style:height="{n.bounds.height}px"
					onclick={(e) => {
						e.stopPropagation();
						click(() => onselect(selected === n.id ? null : n.id))();
					}}
					onkeydown={key(() => onselect(selected === n.id ? null : n.id))}
					onpointerenter={() => (hovered = n.id)}
					onpointerleave={() => (hovered = null)}
				>
					<AssetCard {a} />
				</div>
			{/if}
		{/each}
	</div>

	<div class="controls" role="toolbar" aria-label="Zoom">
		<button type="button" onclick={(e) => (e.stopPropagation(), zoom(1.25))} onpointerdown={(e) => e.stopPropagation()} aria-label="Zoom in">+</button>
		<button type="button" onclick={(e) => (e.stopPropagation(), zoom(0.8))} onpointerdown={(e) => e.stopPropagation()} aria-label="Zoom out">−</button>
		<button type="button" onclick={(e) => (e.stopPropagation(), fit())} onpointerdown={(e) => e.stopPropagation()}>Fit</button>
	</div>
	<p class="hint">Drag to pan · Ctrl/⌘ + scroll to zoom · {Math.round(k * 100)}%</p>
</div>

<style>
	.viewport {
		--node-border: color-mix(in srgb, var(--text) 30%, var(--surface));
		--edge: color-mix(in srgb, var(--text) 22%, var(--page));
		--lit: var(--accent);
		--group-bg: color-mix(in srgb, var(--text) 3%, var(--page));
		--group-border: color-mix(in srgb, var(--text) 14%, var(--page));
		position: relative;
		height: min(75vh, 46rem);
		overflow: hidden;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--page);
		background-image: radial-gradient(color-mix(in srgb, var(--text) 10%, transparent) 1px, transparent 1px);
		background-size: 20px 20px;
		cursor: grab;
		touch-action: none;
		user-select: none;
	}
	.viewport:active {
		cursor: grabbing;
	}
	.canvas {
		position: absolute;
		left: 0;
		top: 0;
		transform-origin: 0 0;
	}
	.canvas > * {
		position: absolute;
	}
	.edges {
		left: 0;
		top: 0;
		overflow: visible;
		pointer-events: none;
	}
	.edge {
		fill: none;
		stroke: var(--edge);
		stroke-width: 4;
	}
	.edge.faded {
		opacity: 0.35;
	}
	.edge.lit {
		stroke: var(--lit);
	}
	.arrow {
		fill: var(--edge);
	}
	.arrow.lit {
		fill: var(--lit);
	}

	/* groups (ExpandedGroupNode.module.css) */
	.group-outline {
		background: var(--group-bg);
		border: 2px solid var(--group-border);
		border-radius: 10px;
		pointer-events: none;
	}
	.group-header {
		height: 60px;
		display: grid;
		grid-template-columns: 1fr auto;
		align-content: center;
		column-gap: 0.75rem;
		padding: 0 16px;
		border: 2px solid var(--group-border);
		border-radius: 10px 10px 0 0;
		background: color-mix(in srgb, var(--text) 7%, var(--page));
		cursor: pointer;
	}
	.group-header:hover {
		background: color-mix(in srgb, var(--text) 11%, var(--page));
	}
	.group-name {
		font-weight: 600;
		font-size: 16px;
	}
	.group-sub {
		grid-row: 2;
		font-size: 12px;
		color: var(--muted);
		font-family: ui-monospace, monospace;
	}
	.fold {
		grid-row: 1 / span 2;
		grid-column: 2;
		align-self: center;
		color: var(--muted);
	}

	/* a collapsed group (CollapsedGroupNode) */
	.collapsed {
		display: flex;
		flex-direction: column;
		justify-content: center;
		gap: 4px;
		padding: 10px 14px;
		border: 2px solid var(--group-border);
		border-radius: 10px;
		background: color-mix(in srgb, var(--text) 7%, var(--page));
		cursor: pointer;
		font-size: 12px;
		transition: scale 150ms linear;
	}
	.collapsed:hover {
		background: color-mix(in srgb, var(--text) 11%, var(--page));
		scale: 1.03;
	}
	.collapsed-title {
		display: flex;
		justify-content: space-between;
		font-size: 16px;
		font-weight: 600;
		margin-bottom: 4px;
	}
	.collapsed-row {
		display: flex;
		justify-content: space-between;
		gap: 0.5rem;
	}
	.counts {
		display: inline-flex;
		align-items: center;
		gap: 4px;
	}
	.dot {
		width: 8px;
		height: 8px;
		border-radius: 50%;
		margin-left: 6px;
	}
	.dot.ok {
		background: var(--good);
	}
	.dot.bad {
		background: var(--critical);
	}
	.dot.none {
		background: var(--muted);
	}

	/* an asset: its card is AssetCard.svelte */
	.asset {
		cursor: pointer;
		transition: opacity 150ms linear;
	}
	.asset:focus-visible {
		outline: none;
	}
	.dimmed {
		opacity: 0.3;
	}
	.muted {
		color: var(--muted);
	}
	.bad-text {
		color: var(--critical);
	}

	/* zoomed far out: names only (Dagster's "minimal" nodes; the assets' in AssetCard.svelte) */
	.minimal .collapsed-row,
	.minimal .group-sub {
		display: none;
	}
	.minimal .collapsed-title,
	.minimal .group-name {
		font-size: 30px;
	}

	.controls {
		position: absolute;
		right: 10px;
		top: 10px;
		display: flex;
		gap: 4px;
		padding: 4px;
		border-radius: 8px;
		background: var(--page);
		box-shadow: 0 0 0 1px var(--border);
	}
	.controls button {
		font: inherit;
		font-size: 0.875rem;
		min-width: 2rem;
		padding: 0.2rem 0.55rem;
		border: 1px solid var(--border);
		border-radius: 6px;
		background: var(--surface);
		color: var(--text);
		cursor: pointer;
	}
	.controls button:hover {
		border-color: var(--muted);
	}
	.hint {
		position: absolute;
		left: 10px;
		bottom: 6px;
		margin: 0;
		font-size: 0.75rem;
		color: var(--muted);
		pointer-events: none;
	}
</style>
