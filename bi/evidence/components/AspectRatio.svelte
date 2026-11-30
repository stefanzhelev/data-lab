<!--
	Keeps a chart at a fixed aspect ratio (16:9 by default) as the page width changes. Evidence
	charts only take a fixed height: `chartAreaHeight`, the plot area in pixels, to which the chart
	adds its title, legend and axis titles. So this measures its own width, and the space the chart
	adds around the plot area, and hands the chart the plot height that makes the whole chart
	width / ratio tall:

	<AspectRatio let:height>
		<LineChart data={by_source} x=year y=twh chartAreaHeight={height}/>
	</AspectRatio>

	Keep the chart on the lines between the tags, with no blank line (markdown would split it).
	Not for horizontal bar charts or heatmaps: those grow with their number of bars/rows on purpose.
	`ratio` is a number (16/9) or "16:9"; `min` is the smallest plot height, for narrow screens.
-->
<script>
	export let ratio = '16:9';
	export let min = 180; // Evidence's default chartAreaHeight

	$: r = typeof ratio === 'string' ? ratio.split(':').reduce((w, h) => Number(w) / Number(h)) : ratio;

	let width = 0; // this box's width
	let total = 0; // this box's height: the whole chart
	let height = min; // the plot area handed to the chart
	// What the chart adds around the plot area (title, legend, axes) = total - plot height; it doesn't
	// depend on the plot height, so one correction settles it and the next measurement agrees.
	$: if (width && total) {
		const extra = total - height;
		const next = Math.max(min, Math.round(width / r - extra));
		if (Math.abs(next - height) > 1) height = next;
	}
</script>

<div data-aspect-ratio={ratio} bind:clientWidth={width} bind:clientHeight={total}>
	<slot {height} />
</div>
