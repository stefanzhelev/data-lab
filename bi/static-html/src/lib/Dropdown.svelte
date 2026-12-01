<!--
	A labelled select, like Evidence's <Dropdown>: <Dropdown label="Country" options={names} bind:value />
	It only picks a value; the page fetches the precomputed result for it (no SQL in the browser).
-->
<script>
	/** @type {{label: string, options: string[], value: string}} */
	let { label, options, value = $bindable() } = $props();
	const id = `dropdown-${Math.random().toString(36).slice(2, 8)}`;
</script>

<div class="dropdown">
	<label for={id}>{label}</label>
	<select {id} bind:value>
		{#each options as option (option)}
			<option value={option}>{option}</option>
		{/each}
	</select>
</div>

<style>
	.dropdown {
		display: inline-flex;
		flex-direction: column;
		gap: 0.25rem;
	}
	label {
		font-size: 0.875rem;
		color: var(--muted);
	}
	select {
		font: inherit;
		color: var(--text);
		background: var(--surface);
		border: 1px solid var(--border);
		border-radius: 6px;
		padding: 0.35rem 0.5rem;
		min-width: 14rem;
	}
</style>
