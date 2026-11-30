<!--
	One line of filter pills: "All …" (allLabel) first, then one pill per item. Pills that don't fit on the line
	go into a "More" dropdown at its end. Widths are measured from an invisible copy of every pill,
	and re-measured when the row's width changes. Before that (prerender, first paint) the row just
	clips, so it never wraps.

	<PillRow label="Topic" allLabel="All topics" items={[{key: 'Energy', label: 'Energy'}]} bind:selected />
	An item may have `icon: {light, dark}` (image URLs per theme), shown before its label.
	`selected` is an item key, or null for "All"; clicking the selected pill goes back to All.
-->
<script>
	import { onMount, tick } from 'svelte';

	export let label; // for screen readers, e.g. "Topic"
	export let allLabel = 'All'; // the first pill, e.g. "All topics"
	/** @type {Array<{key: string, label: string, icon?: {light: string, dark: string}}>} */
	export let items = [];
	/** @type {string | null} */
	export let selected = null;

	const GAP = 8; // gap-2
	let width = 0; // the row's width
	let measure; // the invisible copy: All, More, then every item
	let fits = items.length; // how many items are shown on the line
	let open = false;
	let more; // the More button and its menu

	async function layout() {
		await tick();
		if (!measure || !width) return;
		const [all, moreBtn, ...pills] = [...measure.children].map((el) => el.offsetWidth);
		const total = pills.reduce((sum, w) => sum + GAP + w, all);
		if (total <= width) return (fits = pills.length);
		let used = all, n = 0;
		while (n < pills.length && used + GAP + pills[n] + GAP + moreBtn <= width) used += GAP + pills[n++];
		fits = n;
	}
	onMount(layout);
	$: width, items, allLabel, layout();

	$: shown = items.slice(0, fits);
	$: hidden = items.slice(fits);
	$: moreActive = hidden.some((i) => i.key === selected);
	$: if (!hidden.length) open = false;

	const pick = (key) => {
		selected = key === null || selected === key ? null : key;
		open = false;
	};
	const outside = (e) => open && more && !more.contains(e.target) && (open = false);

	const pill = 'inline-flex shrink-0 items-center gap-1.5 whitespace-nowrap rounded-full border px-3 py-1 text-sm transition-colors';
	const off = 'border-base-300 text-base-content-muted hover:border-base-content-muted hover:text-base-content';
	const on = 'border-primary bg-primary/10 text-primary';
</script>

<svelte:window on:click={outside} on:keydown={(e) => e.key === 'Escape' && (open = false)} />

<div class="relative" bind:clientWidth={width}>
	<!-- invisible copy for measuring: All …, More, then every item -->
	<div bind:this={measure} aria-hidden="true" class="pointer-events-none invisible absolute left-0 top-0 flex gap-2">
		<span class={pill}>{allLabel}</span>
		<span class={pill}>More <span class="text-xs">▾</span></span>
		{#each items as item (item.key)}
			<span class={pill}>
				{#if item.icon}<span class="h-4 w-4"></span>{/if}{item.label}
			</span>
		{/each}
	</div>

	<div role="group" aria-label={label} class="flex items-center gap-2 overflow-hidden">
		<button type="button" class="{pill} {selected === null ? on : off}" aria-pressed={selected === null}
			on:click={() => pick(null)}>{allLabel}</button>
		{#each shown as item (item.key)}
			<button type="button" class="{pill} {selected === item.key ? on : off}" aria-pressed={selected === item.key}
				on:click={() => pick(item.key)}>
				{#if item.icon}
					<img src={item.icon.light} alt="" class="block h-4 w-4 dark:hidden" />
					<img src={item.icon.dark} alt="" class="hidden h-4 w-4 dark:block" />
				{/if}
				{item.label}
			</button>
		{/each}
		{#if hidden.length}
			<div bind:this={more} class="shrink-0">
				<button type="button" class="{pill} {moreActive ? on : off}" aria-haspopup="true" aria-expanded={open}
					on:click={() => (open = !open)}>More <span class="text-xs">▾</span></button>
			</div>
		{/if}
	</div>

	{#if open && hidden.length}
		<!-- outside the clipped row, so it can hang below it; right-aligned under More -->
		<ul class="absolute right-0 top-full z-30 mt-2 min-w-[12rem] list-none rounded-lg border border-base-300 bg-base-100 p-1 shadow-lg"
			on:click|stopPropagation role="menu">
			{#each hidden as item (item.key)}
				<li class="m-0 p-0" role="none">
					<button type="button" role="menuitemcheckbox" aria-checked={selected === item.key}
						class="flex w-full items-center gap-2 rounded-md px-3 py-1.5 text-left text-sm hover:bg-base-200
							{selected === item.key ? 'text-primary' : 'text-base-content'}"
						on:click={() => pick(item.key)}>
						{#if item.icon}
							<img src={item.icon.light} alt="" class="block h-4 w-4 dark:hidden" />
							<img src={item.icon.dark} alt="" class="hidden h-4 w-4 dark:block" />
						{/if}
						<span class="flex-1">{item.label}</span>
						{#if selected === item.key}<span aria-hidden="true">✓</span>{/if}
					</button>
				</li>
			{/each}
		</ul>
	{/if}
</div>
