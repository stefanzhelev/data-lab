<!--
	A row of buttons that picks one value, like Evidence's <ButtonGroup>:
	<ButtonGroup label="Sector" options={['All sectors', 'Industry']} bind:value />
	`options` are values, or {value, label} pairs. Like a dropdown, it only picks; the page fetches
	the precomputed result for the value.
-->
<script>
	/** @type {{label: string, options: (string | {value: string, label: string})[], value: string}} */
	let { label, options, value = $bindable() } = $props();
	const items = $derived(options.map((o) => (typeof o === 'string' ? { value: o, label: o } : o)));
</script>

<div class="button-group" role="group" aria-label={label}>
	{#each items as item (item.value)}
		<button type="button" class:on={value === item.value} aria-pressed={value === item.value} onclick={() => (value = item.value)}>
			{item.label}
		</button>
	{/each}
</div>

<style>
	.button-group {
		display: inline-flex;
		flex-wrap: wrap;
		border: 1px solid var(--border);
		border-radius: 6px;
		overflow: hidden;
	}
	button {
		font: inherit;
		font-size: 0.875rem;
		padding: 0.35rem 0.8rem;
		color: var(--muted);
		background: var(--surface);
		border: 0;
		border-right: 1px solid var(--border);
		cursor: pointer;
	}
	button:last-child {
		border-right: 0;
	}
	button:hover {
		color: var(--text);
	}
	button.on {
		color: var(--accent);
		background: color-mix(in srgb, var(--accent) 12%, var(--surface));
	}
</style>
