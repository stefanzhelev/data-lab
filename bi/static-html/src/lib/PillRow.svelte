<!--
	One line of filter pills (a port of bi/evidence/components/PillRow.svelte): "All …" first, then
	one pill per item. Pills that don't fit on the line go into a "More" menu at its end. Widths are
	measured from an invisible copy of every pill, again whenever the row's width changes; before
	that (prerender, first paint) the row just clips, so it never wraps.

	<PillRow label="Topic" allLabel="All topics" items={[{key: 'Energy', label: 'Energy'}]} bind:selected />
	An item may have `icon: {light, dark}` (image URLs per theme), shown before its label.
	`selected` is an item key, or null for "All"; clicking the selected pill goes back to All.
	`max` caps the pills shown on the line even when more would fit; the rest go into More.
-->
<script>
	import { tick } from 'svelte';

	/** @type {{label: string, allLabel?: string, items: {key: string, label: string, icon?: {light: string, dark: string}}[], selected?: string | null, max?: number}} */
	let { label, allLabel = 'All', items, selected = $bindable(null), max = Infinity } = $props();

	const GAP = 8;
	let width = $state(0);
	/** @type {HTMLDivElement | undefined} */
	let measure = $state();
	let fits = $state(Infinity);
	let open = $state(false);
	/** @type {HTMLDivElement | undefined} */
	let more = $state();
	/** @type {HTMLUListElement | undefined} */
	let menu = $state();
	// The menu's left edge, in the row: under the More button, moved left if it would overflow the row.
	let menuLeft = $state(0);
	$effect(() => {
		if (!open || !more || !menu) return;
		void width;
		menuLeft = Math.max(0, Math.min(more.offsetLeft, width - menu.offsetWidth));
	});

	$effect(() => {
		// re-measure when the row's width, the items or the All label change
		void width, items, allLabel, max;
		tick().then(() => {
			if (!measure || !width) return;
			const [all, moreBtn, ...pills] = [...measure.children].map((el) => /** @type {HTMLElement} */ (el).offsetWidth);
			if (pills.length <= max && pills.reduce((sum, w) => sum + GAP + w, all) <= width) return (fits = pills.length);
			let used = all;
			let n = 0;
			while (n < Math.min(pills.length, max) && used + GAP + pills[n] + GAP + moreBtn <= width) used += GAP + pills[n++];
			fits = n;
		});
	});

	const shown = $derived(items.slice(0, Math.min(fits, max)));
	const hidden = $derived(items.slice(Math.min(fits, max)));
	const moreActive = $derived(hidden.some((i) => i.key === selected));
	$effect(() => {
		if (!hidden.length) open = false;
	});

	/** @param {string | null} key */
	function pick(key) {
		selected = key === null || selected === key ? null : key;
		open = false;
	}
	/** @param {MouseEvent} e */
	const outside = (e) => open && more && !more.contains(/** @type {Node} */ (e.target)) && (open = false);
</script>

<svelte:window onclick={outside} onkeydown={(e) => e.key === 'Escape' && (open = false)} />

{#snippet icon(/** @type {{icon?: {light: string, dark: string}}} */ item)}
	{#if item.icon}
		<img src={item.icon.light} alt="" class="icon light-only" />
		<img src={item.icon.dark} alt="" class="icon dark-only" />
	{/if}
{/snippet}

<div class="pill-row" bind:clientWidth={width}>
	<!-- invisible copy for measuring: All …, More, then every item -->
	<div bind:this={measure} aria-hidden="true" class="measure">
		<span class="pill">{allLabel}</span>
		<span class="pill">More <small>▾</small></span>
		{#each items as item (item.key)}
			<span class="pill">{#if item.icon}<span class="icon"></span>{/if}{item.label}</span>
		{/each}
	</div>

	<div role="group" aria-label={label} class="line">
		<button type="button" class="pill" class:on={selected === null} aria-pressed={selected === null} onclick={() => pick(null)}>
			{allLabel}
		</button>
		{#each shown as item (item.key)}
			<button type="button" class="pill" class:on={selected === item.key} aria-pressed={selected === item.key} onclick={() => pick(item.key)}>
				{@render icon(item)}{item.label}
			</button>
		{/each}
		{#if hidden.length}
			<div bind:this={more}>
				<button type="button" class="pill" class:on={moreActive} aria-haspopup="true" aria-expanded={open} onclick={() => (open = !open)}>
					More <small>▾</small>
				</button>
			</div>
		{/if}
	</div>

	{#if open && hidden.length}
		<!-- outside the clipped row, so it can hang below it; under More -->
		<ul class="menu" role="menu" bind:this={menu} style:left="{menuLeft}px">
			{#each hidden as item (item.key)}
				<li role="none">
					<button type="button" role="menuitemcheckbox" aria-checked={selected === item.key} class:on={selected === item.key}
						onclick={(e) => (e.stopPropagation(), pick(item.key))}>
						{@render icon(item)}
						<span class="grow">{item.label}</span>
						{#if selected === item.key}<span aria-hidden="true">✓</span>{/if}
					</button>
				</li>
			{/each}
		</ul>
	{/if}
</div>

<style>
	.pill-row {
		position: relative;
	}
	.measure {
		position: absolute;
		top: 0;
		left: 0;
		/* no width of its own, so the copy of every pill doesn't widen the page on a small screen; the
		   pills inside don't shrink (flex-shrink: 0), so their widths are still measured as they are */
		width: 0;
		overflow: hidden;
		display: flex;
		gap: 8px;
		visibility: hidden;
		pointer-events: none;
	}
	.line {
		display: flex;
		align-items: center;
		gap: 8px;
		overflow: hidden;
	}
	.pill {
		display: inline-flex;
		flex-shrink: 0;
		align-items: center;
		gap: 0.4rem;
		white-space: nowrap;
		border: 1px solid var(--border);
		border-radius: 999px;
		padding: 0.25rem 0.75rem;
		font: inherit;
		font-size: 0.875rem;
		color: var(--muted);
		background: none;
		cursor: pointer;
		transition: color 0.15s, border-color 0.15s;
	}
	.pill:hover {
		color: var(--text);
		border-color: var(--muted);
	}
	.pill.on {
		color: var(--accent);
		border-color: var(--accent);
		background: color-mix(in srgb, var(--accent) 10%, transparent);
	}
	.icon {
		display: inline-block;
		width: 1rem;
		height: 1rem;
		object-fit: contain;
	}
	small {
		font-size: 0.7rem;
	}
	.menu {
		position: absolute;
		top: 100%;
		z-index: 30;
		min-width: 12rem;
		width: max-content; /* its own width wherever it sits, not squeezed at the row's right edge */
		margin: 0.5rem 0 0;
		padding: 0.25rem;
		list-style: none;
		background: var(--surface);
		border: 1px solid var(--border);
		border-radius: 8px;
		box-shadow: 0 8px 24px rgb(0 0 0 / 0.25);
	}
	.menu button {
		display: flex;
		align-items: center;
		gap: 0.5rem;
		width: 100%;
		padding: 0.35rem 0.75rem;
		font: inherit;
		font-size: 0.875rem;
		text-align: left;
		color: var(--text);
		background: none;
		border: 0;
		border-radius: 6px;
		cursor: pointer;
	}
	.menu button:hover {
		background: var(--page);
	}
	.menu button.on {
		color: var(--accent);
	}
	.grow {
		flex: 1;
	}
</style>
