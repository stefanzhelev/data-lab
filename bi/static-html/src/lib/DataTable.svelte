<!--
	A table with search and pages, like Evidence's <DataTable>. Searching and paging only filter the
	rows the JSON already holds.

	<DataTable name="electricity-by-country" table={data.latest_table} columns={[{key: 'country', label: 'Country'},
		{key: 'generation_twh', label: 'TWh', fmt: 'num1'}]} rows={10} search />
	Hovering shows the save-image and download-data buttons: the image is the rows on screen, the
	CSV every row that matches the search. `name` is the files' name.
	A column with `href: (row) => url` shows its values as links (opened in a new tab); `wrap`
	lets a long text column wrap. `rows={Infinity}` shows every row, without a pager.
-->
<script>
	import { objects } from './data.js';
	import ExportButtons from './ExportButtons.svelte';
	import { downloadCsv, downloadTablePng } from './export.js';
	import { format } from './format.js';

	/** @type {{name: string, table: import('./data.js').Table, columns: {key: string, label: string, fmt?: string, href?: (row: Record<string, any>) => string, wrap?: boolean}[], rows?: number, search?: boolean}} */
	let { name, table, columns, rows = 10, search = false } = $props();

	let query = $state('');
	let page = $state(0);

	const all = $derived(objects(table));
	const shown = $derived.by(() => {
		const q = query.trim().toLowerCase();
		if (!q) return all;
		return all.filter((row) => columns.some((c) => typeof row[c.key] === 'string' && row[c.key].toLowerCase().includes(q)));
	});
	const pages = $derived(Math.max(1, Math.ceil(shown.length / rows)));
	const visible = $derived(rows === Infinity ? shown : shown.slice(page * rows, page * rows + rows));

	const numeric = (/** @type {string} */ key) => typeof all[0]?.[key] === 'number';

	const keys = $derived(columns.map((c) => c.key));
	const saveImage = () => downloadTablePng(columns, keys, visible, name);
	// the shown columns, every row that matches the search
	const downloadData = () => downloadCsv({ columns: keys, rows: shown.map((r) => keys.map((k) => r[k])) }, name);
</script>

<div class="data-table exportable">
	<ExportButtons onimage={saveImage} ondata={downloadData} />
	{#if search}
		<input type="search" placeholder="Search" aria-label="Search the table" bind:value={query} oninput={() => (page = 0)} />
	{/if}
	<!-- a table wider than the screen scrolls on its own, not the whole page -->
	<div class="scroll">
		<table>
			<thead>
				<tr>
					{#each columns as c (c.key)}
						<th class:num={numeric(c.key)}>{c.label}</th>
					{/each}
				</tr>
			</thead>
			<tbody>
				{#each visible as row, i (i)}
					<tr>
						{#each columns as c (c.key)}
							<td class:num={numeric(c.key)} class:wrap={c.wrap}>
								{#if c.href}
									<a href={c.href(row)} target="_blank" rel="noopener">{row[c.key]}</a>
								{:else}
									{c.fmt ? format(row[c.key], c.fmt) : (row[c.key] ?? '–')}
								{/if}
							</td>
						{/each}
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
	<div class="pager" class:hidden={!search && pages === 1 && rows === Infinity}>
		<span>{shown.length} rows</span>
		{#if pages > 1}
			<button type="button" onclick={() => (page = Math.max(0, page - 1))} disabled={page === 0}>‹</button>
			<span>Page {page + 1} of {pages}</span>
			<button type="button" onclick={() => (page = Math.min(pages - 1, page + 1))} disabled={page === pages - 1}>›</button>
		{/if}
	</div>
</div>

<style>
	input {
		font: inherit;
		color: var(--text);
		background: var(--surface);
		border: 1px solid var(--border);
		border-radius: 6px;
		padding: 0.35rem 0.5rem;
		margin-bottom: 0.5rem;
		width: min(100%, 16rem);
	}
	.scroll {
		overflow-x: auto;
	}
	table {
		width: 100%;
		border-collapse: collapse;
		font-size: 0.9rem;
	}
	th,
	td {
		text-align: left;
		padding: 0.4rem 0.6rem;
		border-bottom: 1px solid var(--border);
	}
	th {
		color: var(--muted);
		font-weight: 500;
	}
	td {
		white-space: nowrap;
	}
	td.wrap {
		white-space: normal;
		overflow-wrap: anywhere; /* long URLs in text */
	}
	.num {
		text-align: right;
		font-variant-numeric: tabular-nums;
	}
	.pager {
		display: flex;
		gap: 0.75rem;
		align-items: center;
		justify-content: flex-end;
		color: var(--muted);
		font-size: 0.875rem;
		padding-top: 0.5rem;
	}
	.pager.hidden {
		display: none;
	}
	.pager span:first-child {
		margin-right: auto;
	}
	button {
		font: inherit;
		color: var(--text);
		background: none;
		border: 1px solid var(--border);
		border-radius: 6px;
		padding: 0 0.6rem;
		cursor: pointer;
	}
	button:disabled {
		opacity: 0.4;
		cursor: default;
	}
</style>
