// Chart options from a wide table (first column = x or category, one column per series), for
// <Chart option={...}/>. The building blocks of the Evidence-style charts:
//
//   seriesChart(t, { kind: 'line' })                 LineChart
//   seriesChart(t, { kind: 'area' })                 AreaChart (stacked)
//   seriesChart(t, { kind: 'bar' })                  BarChart, vertical (stacked)
//   barChart(t)                                      BarChart with swapXY (horizontal, in table order)
//
// Each returns a function of the theme's palette. Series colours follow the series' names (Coal is
// the same colour on every chart, see SLOTS), so a filter that changes which series are shown does
// not repaint the others.
import { axis, legend, tooltip } from './echarts.js';
import { format } from './format.js';

/** @typedef {import('./data.js').Table} Table */
/** @typedef {import('./palette.js').Palette} Palette */

// Fixed categorical slots for the names that recur across charts (the slot order of
// src/lib/palette.js); other names take the free slots in order.
/** @type {Record<string, number>} */
const SLOTS = {};
const GROUPS = [
	['Coal', 'Solid fossil fuels', 'Hard coal', 'Coal and peat'],
	['Gas', 'Natural gas'],
	['Oil', 'Oil and petroleum products', 'Oil and other'],
	['Nuclear'],
	['Hydro'],
	['Wind', 'Onshore wind'],
	['Solar', 'Solar PV'],
	['Renewables and biofuels', 'Renewables', 'Bioenergy', 'Other renewables', 'Biofuels and waste']
];
GROUPS.forEach((names, slot) => names.forEach((n) => (SLOTS[n] = slot)));

/**
 * Colours for a chart's series, by name: known names keep their slot, the rest fill the free ones;
 * a single series with no slot of its own takes the brand colour.
 * @param {string[]} names
 * @param {Palette} p
 */
export function seriesColors(names, p) {
	// a lone series that isn't a recurring name (a source with its own slot) is just "the data": brand colour
	if (names.length === 1 && SLOTS[names[0]] === undefined) return [p.brand];
	const used = new Set();
	/** @type {(number | undefined)[]} */
	const slots = names.map((n) => {
		const s = SLOTS[n];
		if (s === undefined || used.has(s)) return undefined;
		used.add(s);
		return s;
	});
	let next = 0;
	return slots.map((s) => {
		if (s !== undefined) return p.series[s];
		while (used.has(next) && next < p.series.length) next++;
		used.add(next);
		return p.series[next % p.series.length];
	});
}

/** The series columns of a wide table: every column but the first, "Other…" ones last. @param {Table} t */
function seriesOf(t) {
	const names = t.columns.slice(1);
	return [...names.filter((n) => !n.startsWith('Other')), ...names.filter((n) => n.startsWith('Other'))];
}

/**
 * Options shared by both chart kinds.
 * @typedef {object} Common
 * @property {string} [fmt] number format of values (format.js), for axis and tooltip
 * @property {string} [unit] appended to values in the tooltip, e.g. ' TWh'
 * @property {string} [yName] the value axis title
 * @property {string[]} [series] which columns to draw (default: all but the first)
 * @property {Record<string, string>} [names] legend names for columns
 * @property {{value: number, label: string}[]} [marks] reference lines on the value axis
 * @property {number} [min]
 * @property {number} [max]
 * @property {string[]} [colors] explicit colours (default: seriesColors)
 */

/** @param {Common} o */
const valueFormatter = (o) => (/** @type {number} */ v) => format(v, o.fmt ?? 'num0', { suffix: o.unit ?? '' });

/**
 * Reference lines on the first series, labelled at the end of the line.
 * @param {Common['marks']} marks
 * @param {Palette} p
 * @param {'yAxis' | 'xAxis'} on
 */
function markLine(marks, p, on) {
	if (!marks?.length) return undefined;
	return {
		silent: true,
		symbol: 'none',
		lineStyle: { color: p.muted, type: 'dashed', width: 1 },
		label: { color: p.muted, formatter: '{b}', position: 'insideEndTop' },
		data: marks.map((m) => ({ name: m.label, [on]: m.value }))
	};
}

/**
 * Lines, stacked areas or stacked vertical bars over a category axis (years, months, half-years),
 * or a time axis for 'YYYY-MM' months (xType: 'time').
 * @param {Table} t
 * @param {Common & {kind?: 'line' | 'area' | 'bar', xType?: 'category' | 'time', stack?: boolean, legend?: boolean}} [o]
 */
export function seriesChart(t, o = {}) {
	const kind = o.kind ?? 'line';
	const names = o.series ?? seriesOf(t);
	const stack = o.stack ?? kind !== 'line';
	const xType = o.xType ?? 'category';
	return (/** @type {Palette} */ p) => {
		const colors = o.colors ?? seriesColors(names, p);
		const showLegend = o.legend ?? names.length > 1;
		// 'YYYY-MM' months on a time axis
		const dimensions = xType === 'time' ? [{ name: t.columns[0], type: 'time' }, ...t.columns.slice(1)] : t.columns;
		// A stack breaks at a missing value (e.g. a month with a confidential figure): count it as 0
		// in rows that have other values.
		const source = stack
			? t.rows.map((r) => (r.slice(1).some((v) => v != null) ? [r[0], ...r.slice(1).map((v) => v ?? 0)] : r))
			: t.rows;
		return {
			dataset: { dimensions, source },
			legend: showLegend ? legend(p) : undefined,
			// without a legend, less room at the top; with one, the default grid (echarts.js base). Left
			// out rather than undefined, which would replace the default when the options are merged.
			...(showLegend ? {} : { grid: { left: 8, right: 16, top: 32, bottom: 8, containLabel: true } }),
			tooltip: tooltip(p, { trigger: 'axis', valueFormatter: valueFormatter(o) }),
			xAxis: axis(p, { type: xType, boundaryGap: kind === 'bar' }),
			yAxis: axis(p, {
				name: o.yName,
				min: o.min,
				max: o.max,
				axisLabel: { color: p.muted, formatter: (/** @type {number} */ v) => format(v, o.fmt ?? 'num0') }
			}),
			series: names.map((name, i) => ({
				type: kind === 'bar' ? 'bar' : 'line',
				name: o.names?.[name] ?? name,
				encode: { x: t.columns[0], y: name },
				color: colors[i],
				showSymbol: false,
				connectNulls: false,
				...(kind === 'line' ? { lineStyle: { width: 2 } } : {}),
				...(kind === 'area' ? { stack: 'total', areaStyle: { opacity: 0.9 }, lineStyle: { width: 0 } } : {}),
				...(kind === 'bar' && stack ? { stack: 'total' } : {}),
				...(kind === 'bar' ? { barMaxWidth: 28, itemStyle: { borderColor: p.surface, borderWidth: names.length > 1 ? 1 : 0 } } : {}),
				markLine: i === 0 ? markLine(o.marks, p, 'yAxis') : undefined
			}))
		};
	};
}

/**
 * Horizontal bars, one row per category in the table's order (first column), one bar or a stack
 * per series column. `grouped` puts the series side by side instead of stacking them.
 * @param {Table} t
 * @param {Common & {grouped?: boolean, xName?: string}} [o]
 */
export function barChart(t, o = {}) {
	const names = o.series ?? seriesOf(t);
	return (/** @type {Palette} */ p) => {
		const colors = o.colors ?? seriesColors(names, p);
		const showLegend = names.length > 1;
		const last = names.length - 1;
		return {
			dataset: { dimensions: t.columns, source: t.rows },
			legend: showLegend ? legend(p) : undefined,
			grid: { left: 8, right: 24, top: showLegend ? 40 : 8, bottom: 28, containLabel: true },
			tooltip: tooltip(p, { trigger: 'axis', axisPointer: { type: 'shadow' }, valueFormatter: valueFormatter(o) }),
			xAxis: axis(p, {
				name: o.xName ?? o.yName,
				nameLocation: 'middle',
				nameGap: 28,
				min: o.min,
				max: o.max,
				axisLabel: { color: p.muted, formatter: (/** @type {number} */ v) => format(v, o.fmt ?? 'num0') }
			}),
			yAxis: axis(p, { type: 'category', inverse: true }),
			series: names.map((name, i) => ({
				type: 'bar',
				name: o.names?.[name] ?? name,
				encode: { x: name, y: t.columns[0] },
				color: colors[i],
				stack: o.grouped ? undefined : 'total',
				barMaxWidth: 18,
				itemStyle: {
					// round the outer end of the bar (or of the stack's last segment)
					borderRadius: o.grouped || i === last ? [0, 3, 3, 0] : 0,
					borderColor: p.surface,
					borderWidth: names.length > 1 && !o.grouped ? 1 : 0
				},
				markLine: i === 0 ? markLine(o.marks, p, 'xAxis') : undefined
			}))
		};
	};
}
