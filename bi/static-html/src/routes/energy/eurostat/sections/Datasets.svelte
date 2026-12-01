<!-- The end of every section: all Eurostat datasets in its group (datasets.sql), linked. -->
<script>
	import DataTable from '#lib/DataTable.svelte';
	import { datasetUrl } from './eurostat.js';

	/** @type {{datasets: import('#lib/data.js').Table, page: string}} */
	let { datasets, page } = $props();

	const rows = $derived({
		columns: datasets.columns.slice(1),
		rows: datasets.rows.filter((r) => r[0] === page).map((r) => r.slice(1))
	});
</script>

<h3>Datasets</h3>
<p class="note">All Eurostat datasets in this group, with links to the Eurostat data browser.</p>
<div class="panel">
	<DataTable
		name="eu-energy-datasets-{page}"
		table={rows}
		rows={Infinity}
		columns={[
			{ key: 'code', label: 'Code', href: (row) => datasetUrl(row.code) },
			{ key: 'title', label: 'Title', wrap: true },
			{ key: 'coverage', label: 'Coverage' },
			{ key: 'last_update', label: 'Last update' }
		]}
	/>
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
</style>
