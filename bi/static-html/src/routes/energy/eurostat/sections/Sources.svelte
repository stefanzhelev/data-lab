<!-- "Data: nrg_bal_s, …": a section's Eurostat datasets, linked to the Eurostat data browser. -->
<script>
	import { datasetUrl } from './eurostat.js';

	/** @type {{codes: string[], children?: import('svelte').Snippet}} */
	let { codes, children } = $props();
</script>

<p class="sources">
	Data:
	{#each codes as code, i (code)}<a href={datasetUrl(code)} target="_blank" rel="noopener"><code>{code}</code></a
		>{i < codes.length - 1 ? ', ' : '.'}
	{/each}
	{#if children}{@render children()}{/if}
</p>

<style>
	.sources {
		color: var(--muted);
		font-size: 0.925rem;
	}
</style>
