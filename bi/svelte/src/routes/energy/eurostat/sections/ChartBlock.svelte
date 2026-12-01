<!--
	One chart of a section, like an Evidence "####" heading with its chart: a title, a note,
	optional controls (a dropdown or buttons) and the chart, saved as `name`.png / .csv.
-->
<script>
	import Chart from '#lib/Chart.svelte';

	/**
	 * @type {{
	 *   title: string, note?: string, name: string,
	 *   data: import('#lib/data.js').Table,
	 *   option: (p: import('#lib/palette.js').Palette) => Record<string, any>,
	 *   controls?: import('svelte').Snippet
	 * }}
	 */
	let { title, note = '', name, data, option, controls } = $props();
</script>

<h3>{title}</h3>
{#if note}<p class="note">{note}</p>{/if}
{#if controls}<div class="controls">{@render controls()}</div>{/if}
<div class="panel">
	<Chart name="eu-energy-{name}" {data} {option} label={title} />
</div>

<style>
	h3 {
		font-size: 1.05rem;
		margin: 2rem 0 0.25rem;
	}
	.note {
		margin: 0;
		color: var(--muted);
	}
	.controls {
		display: flex;
		flex-wrap: wrap;
		align-items: flex-end;
		gap: 1rem;
		margin-top: 0.75rem;
	}
</style>
