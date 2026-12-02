<!--
	An ECharts chart in a 16:9 box. `option` is a function of the theme's palette
	(src/lib/palette.js), so the chart redraws in the new colours when the theme changes:

	<Chart name="world-electricity" data={data.world_by_source}
		option={(p) => ({ dataset: ..., xAxis: axis(p, {...}), series: [...] })} />

	Hovering (or tabbing into) the chart shows two buttons: save the chart as a PNG, and download
	`data`, the table the chart draws, as CSV. `name` is the files' name.
	It resizes with its container. Prerendered pages get an empty box; the chart draws in the browser.
	`height` (px) replaces the 16:9 box, for charts with many categories (a bar per country).
-->
<script>
	import { onMount } from 'svelte';
	import { echarts, base } from './echarts.js';
	import ExportButtons from './ExportButtons.svelte';
	import { download, downloadCsv } from './export.js';
	import { PALETTES } from './palette.js';
	import { theme } from './theme.svelte.js';

	/**
	 * @type {{
	 *   option: (p: import('./palette.js').Palette) => Record<string, any>,
	 *   name: string,
	 *   data?: import('./data.js').Table,
	 *   label?: string,
	 *   height?: number
	 * }}
	 */
	let { option, name, data, label = '', height } = $props();

	/** @type {HTMLDivElement} */
	let el;
	/** @type {import('echarts/core').ECharts | undefined} */
	let chart = $state();

	onMount(() => {
		chart = echarts.init(el);
		const resize = new ResizeObserver(() => chart?.resize());
		resize.observe(el);
		return () => {
			resize.disconnect();
			chart?.dispose();
		};
	});

	$effect(() => {
		if (!chart) return;
		const p = PALETTES[theme.mode];
		chart.setOption({ ...base(p), ...option(p) }, { notMerge: true });
	});

	function saveImage() {
		if (!chart) return;
		// on the theme's surface (the chart itself is transparent), at twice the screen size
		const url = chart.getDataURL({ type: 'png', pixelRatio: 2, backgroundColor: PALETTES[theme.mode].surface });
		download(url, `${name}.png`);
	}

	function downloadData() {
		if (data) downloadCsv(data, name);
	}
</script>

<div class="chart exportable">
	<div class="canvas" bind:this={el} role="img" aria-label={label} style:height={height ? `${height}px` : undefined}
		style:aspect-ratio={height ? 'auto' : undefined}></div>
	<ExportButtons onimage={saveImage} ondata={data ? downloadData : undefined} />
</div>

<style>
	.canvas {
		width: 100%;
		aspect-ratio: 16 / 9;
	}
</style>
