// Saving what a chart or table shows: as CSV (its data) or as a PNG (ExportButtons.svelte).
import { format } from './format.js';

/** Hand the browser a file to save. @param {string} href @param {string} file */
export function download(href, file) {
	const a = document.createElement('a');
	a.href = href;
	a.download = file;
	a.click();
}

/** @param {unknown} v */
const cell = (v) => {
	const s = v == null ? '' : String(v);
	return /[",\n]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s;
};

/**
 * A table as a CSV file.
 * @param {import('./data.js').Table} table
 * @param {string} name file name without .csv
 */
export function downloadCsv(table, name) {
	const csv = [table.columns, ...table.rows].map((row) => row.map(cell).join(',')).join('\n') + '\n';
	const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv' }));
	download(url, `${name}.csv`);
	setTimeout(() => URL.revokeObjectURL(url), 1000);
}

/**
 * Rows drawn as a table on a canvas, in the page's colours, saved as a PNG at twice the size.
 * @param {{label: string, fmt?: string}[]} columns
 * @param {Record<string, any>[]} rows objects with the columns' keys
 * @param {string[]} keys
 * @param {string} name file name without .png
 */
export function downloadTablePng(columns, keys, rows, name) {
	const style = getComputedStyle(document.documentElement);
	const color = (/** @type {string} */ v) => style.getPropertyValue(v).trim();
	const font = getComputedStyle(document.body).fontFamily;
	const scale = 2;
	const pad = 16;
	const rowH = 30;

	const text = rows.map((r) => keys.map((k, i) => (columns[i].fmt ? format(r[k], columns[i].fmt) : String(r[k] ?? '–'))));
	const numeric = keys.map((k) => typeof rows[0]?.[k] === 'number');

	const canvas = document.createElement('canvas');
	const ctx = /** @type {CanvasRenderingContext2D} */ (canvas.getContext('2d'));
	ctx.font = `14px ${font}`;
	const widths = columns.map((c, i) =>
		Math.max(ctx.measureText(c.label).width, ...text.map((t) => ctx.measureText(t[i]).width)) + 24
	);
	const width = widths.reduce((a, b) => a + b, 0) + 2 * pad;
	const height = (rows.length + 1) * rowH + 2 * pad;
	canvas.width = width * scale;
	canvas.height = height * scale;
	ctx.scale(scale, scale);

	ctx.fillStyle = color('--surface');
	ctx.fillRect(0, 0, width, height);
	ctx.textBaseline = 'middle';
	/** @param {string[]} cells @param {number} y @param {string} ink */
	const line = (cells, y, ink) => {
		let x = pad;
		cells.forEach((t, i) => {
			ctx.fillStyle = ink;
			ctx.textAlign = numeric[i] ? 'right' : 'left';
			ctx.fillText(t, numeric[i] ? x + widths[i] - 12 : x + 12, y + rowH / 2);
			x += widths[i];
		});
		ctx.fillStyle = color('--border');
		ctx.fillRect(pad, y + rowH - 1, width - 2 * pad, 1);
	};
	ctx.font = `500 14px ${font}`;
	line(columns.map((c) => c.label), pad, color('--muted'));
	ctx.font = `14px ${font}`;
	text.forEach((t, r) => line(t, pad + (r + 1) * rowH, color('--text')));

	download(canvas.toDataURL('image/png'), `${name}.png`);
}
