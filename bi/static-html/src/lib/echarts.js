// ECharts with only the parts the pages use (smaller bundle than `import * as echarts from 'echarts'`).
// Add a chart type or component here when a page needs it.
import * as echarts from 'echarts/core';
import { BarChart, HeatmapChart, LineChart, ScatterChart } from 'echarts/charts';
import {
	DatasetComponent,
	GridComponent,
	LegendComponent,
	MarkAreaComponent,
	MarkLineComponent,
	TooltipComponent,
	VisualMapComponent
} from 'echarts/components';
import { CanvasRenderer } from 'echarts/renderers';

echarts.use([
	BarChart,
	HeatmapChart,
	LineChart,
	ScatterChart,
	DatasetComponent,
	GridComponent,
	LegendComponent,
	MarkAreaComponent,
	MarkLineComponent,
	TooltipComponent,
	VisualMapComponent,
	CanvasRenderer
]);

export { echarts };

/** @typedef {import('./palette.js').Palette} Palette */

const FONT = 'system-ui, -apple-system, "Segoe UI", sans-serif';

/**
 * What every chart shares; Chart.svelte merges the page's option over it.
 * @param {Palette} p
 */
export const base = (p) => ({
	backgroundColor: 'transparent',
	color: p.series,
	textStyle: { fontFamily: FONT, color: p.text },
	animationDuration: 400,
	// room at the top for the legend line and, under it, the y axis title (axis() puts it there)
	grid: { left: 8, right: 16, top: 64, bottom: 8, containLabel: true }
});

/**
 * A legend in the chart's top line, in the secondary ink.
 * @param {Palette} p
 */
export const legend = (p, extra = {}) => ({
	top: 0,
	left: 0,
	right: 80, // clear of the chart's save/download buttons (Chart.svelte)
	icon: 'roundRect',
	itemWidth: 12,
	itemHeight: 12,
	textStyle: { color: p.muted },
	...extra
});

/**
 * Tooltip styled for the theme. trigger 'axis' for lines and areas, 'item' for bars, dots, cells.
 * @param {Palette} p
 */
export const tooltip = (p, extra = {}) => ({
	backgroundColor: p.surface,
	borderColor: p.axis,
	textStyle: { color: p.text, fontFamily: FONT },
	...extra
});

/**
 * An axis with recessive lines: hairline grid on value axes, a baseline on category axes.
 * @param {Palette} p
 * @param {Record<string, any>} [extra]
 */
export function axis(p, extra = {}) {
	const value = !extra.type || extra.type === 'value' || extra.type === 'log';
	return {
		type: 'value',
		axisLabel: { color: p.muted },
		axisLine: { show: !value, lineStyle: { color: p.axis } },
		axisTick: { show: false },
		splitLine: { show: value, lineStyle: { color: p.grid } },
		// a y axis title reads left to right above the axis, not centred on it (and clipped)
		nameTextStyle: { color: p.muted, align: extra.nameLocation === 'middle' ? 'center' : 'left' },
		...extra
	};
}
