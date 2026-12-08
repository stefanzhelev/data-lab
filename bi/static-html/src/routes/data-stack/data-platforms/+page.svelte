<script>
	// Data Platforms Compared: one TPC-H pipeline, raw to curated, on several platforms (hot storage + compute;
	// cold storage is always the Hugging Face S3 buckets), measured on Hugging Face Jobs only: the same
	// hardware every run, so the platforms are what differs (no runtime comparison: the article is about platforms).
	// The numbers come from the runs' records (sources/data-platforms/, read by +page.js); the findings' prose
	// quotes them from findings.json, so it follows the data when runs are added, but re-read it after a new
	// scale or platform. The pipeline: dbt/models/data-platforms/, dagster/data_lab_dagster/platforms.py,
	// data-platforms/run.sh, .github/workflows/data-platforms.yml (data-platforms/README.md).
	import BigValue from '#lib/BigValue.svelte';
	import Chart from '#lib/Chart.svelte';
	import DataTable from '#lib/DataTable.svelte';
	import PageTitle from '#lib/PageTitle.svelte';
	import { barChart } from '#lib/charts.js';
	import { objects } from '#lib/data.js';

	let { data } = $props();
	const f = $derived(objects(data.findings)[0]);

	/** The platforms: hot storage + compute. Cold storage is S3 for all of them. */
	const PLATFORMS = [
		{
			name: 'DuckDB in memory',
			status: 'Measured',
			hot: 'None: tables live in memory for one run',
			compute: 'DuckDB (dbt-duckdb)',
			why: 'The baseline. Reads raw from S3, builds and tests every model in memory, exports the curated parquet and keeps nothing else.'
		},
		{
			name: 'DuckLake',
			status: 'Measured',
			hot: 'DuckLake: catalog in Postgres (Neon, us-east-2), data as parquet in S3',
			compute: 'DuckDB (dbt-duckdb)',
			why: 'What the lab runs today. Tables persist between runs, with snapshots and time travel, and anyone with the catalog can query them.'
		},
		{
			name: 'ClickHouse',
			status: 'Measured',
			hot: 'MergeTree tables on the machine’s disk, discarded after the run',
			compute: 'ClickHouse server started for the run (dbt-clickhouse)',
			why: 'A different engine on the same terms as in-memory DuckDB: no deployed instance; reads and writes S3 with its s3() function.'
		},
		{
			name: 'Snowflake',
			status: 'Planned',
			hot: 'Snowflake tables (its own storage, on AWS)',
			compute: 'A Snowflake warehouse on AWS us-east-1 (dbt-snowflake)',
			why: 'The managed warehouse, in the region of the Hugging Face buckets, reading and writing them through S3-compatible stages.'
		},
		{
			name: 'DuckLake, published as Iceberg',
			status: 'Planned',
			hot: 'DuckLake, plus Iceberg metadata for its tables',
			compute: 'DuckDB',
			why: 'What it costs to keep DuckLake as the writer and let Iceberg readers (Spark, Trino, Snowflake) read the same tables.'
		}
	];

	/** Where each platform's files go, in the raw and curated buckets. */
	const LAYOUT = [
		's3://data-lab-raw/data-platforms/<platform>/tpch/sf<scale>/<table>.parquet',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/mart/<mart>.parquet',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/runs/<run>.json'
	].join('\n');

	/** Still to measure. */
	const NEXT = [
		{ name: 'Snowflake', what: 'once the AWS us-east-1 account is set up.' },
		{ name: 'Scale', what: 'the same runs at sf10 and sf100, until a platform no longer fits the machine.' },
		{ name: 'Re-runs', what: 'nothing changed, and one new snapshot: where persisted tables such as DuckLake’s should pay off.' },
		{ name: 'DuckLake’s catalog', what: 'in the region of the buckets: it is in Postgres in us-east-2 today, a region away from its data.' },
		{ name: 'Cost', what: 'per run (compute minutes, requests) and per month at rest (catalog, stored tables).' },
		{ name: 'DuckLake as Iceberg', what: 'the extra step, and what it costs.' }
	];
</script>

<PageTitle />

<p class="lede">
	A data platform is three things: cold storage for the files that come in and go out, hot storage for the tables in between, and
	compute to turn one into the other. This article runs one pipeline, from raw files to curated parquet, on several platforms and
	compares them.
</p>
<p>
	Cold storage stays the same throughout: the raw files and the curated parquet are in S3 (the Hugging Face buckets the lab already
	uses, in AWS us-east-1). What changes is the hot storage and the compute in the middle. The code is the same as well: one dbt
	project and one Dagster job, with each platform a dbt target rather than a copy.
</p>

<aside class="callout">
	<strong>First results: TPC-H at scale factor 1, {f.runs} runs, last on {f.last_run}.</strong>
	Three runs per platform, each in a fresh container on the same hardware: {f.cpus} CPUs and {f.memory_gb} GB ({f.cpu_model}),
	in the cloud region of the buckets. Snowflake, larger scales, re-runs and cost are still to come.
</aside>

<div class="kpis">
	<BigValue title="DuckDB in memory" value={f.duckdb} fmt="num1" suffix=" s" />
	<BigValue title="ClickHouse" value={f.clickhouse} fmt="num1" suffix=" s" />
	<BigValue title="DuckLake" value={f.ducklake} fmt="num1" suffix=" s" />
</div>

<h2>Raw to curated, at scale factor 1</h2>
<p>
	The median time dbt took to read the raw files, build and test every table and write the curated parquet: about 6 million order
	lines through six staging tables, one wide table, four marts and 25 tests.
</p>
<div class="panel">
	<Chart
		name="data-platforms-dbt-time"
		data={data.dbt_time}
		label="Median dbt time, raw to curated, TPC-H sf1, by platform"
		height={200}
		option={barChart(data.dbt_time, { xName: 'Seconds (median of 3 runs)', fmt: 'num0', unit: ' s' })}
	/>
</div>

<h2>Findings</h2>
<ol class="findings">
	<li>
		<strong>Nothing beats keeping it all in memory, at this size.</strong> In-memory DuckDB read the raw files once, built and tested
		everything in RAM and wrote the curated parquet in {f.duckdb} s, using {f.duckdb_mem} GB. Nothing survives the run but the
		curated files, which is all a pipeline that rebuilds from raw every time needs.
	</li>
	<li>
		<strong>Persisted tables cost {f.ducklake_vs_duckdb}× the time.</strong> DuckLake took {f.ducklake} s. Every table it builds is
		written to S3 as parquet and registered in its Postgres catalog, and every test reads it back: models took {f.ducklake_models} s
		against {f.duckdb_models} s in memory, tests {f.ducklake_tests} s against {f.duckdb_tests} s. It used the least memory
		({f.ducklake_mem} GB), because the data lives in storage, not RAM. What it buys is tables that outlive the run, with snapshots
		and time travel, which anyone with the catalog can query; re-runs, where that should pay back, are next.
	</li>
	<li>
		<strong>ClickHouse is close behind, and works harder for it.</strong> {f.clickhouse} s, {f.clickhouse_vs_duckdb}× DuckDB’s, with
		the CPUs busier (peak {f.clickhouse_cpu}% against {f.duckdb_cpu}%) and more memory ({f.clickhouse_mem} GB). A server takes its
		queries over HTTP and keeps its tables on disk, where DuckDB runs inside the dbt process.
	</li>
	<li>
		<strong>The same SQL is not the same everywhere.</strong> In ClickHouse, a column alias shadows the column it is named after, so
		<code>sum(revenue) as revenue</code> turned a later <code>sum(revenue * (1 + tax))</code> into an aggregate of an aggregate; the
		fix is the rule that applies anyway, never naming an aggregate after its column (<code>sum_revenue</code>). And ClickHouse’s cast
		to decimal truncates where DuckDB’s rounds: the reconciliation test caught 10,000 customer totals drifting apart, so every total
		is now rounded before its cast. One dbt project ran on all three platforms, with two macros for what differs (reading and
		writing S3) and these two fixes.
	</li>
</ol>

<h2>All results</h2>
<p>
	Medians over the runs. Model and test seconds are summed over dbt’s nodes, which run four at a time, so they can add up to more than
	the dbt time. Memory is what the run added to the container’s use; CPU peak is a share of its {f.cpus} CPUs.
</p>
<DataTable
	name="data-platforms-results"
	table={data.results}
	rows={Infinity}
	columns={[
		{ key: 'platform', label: 'Platform' },
		{ key: 'scale', label: 'Scale' },
		{ key: 'runs', label: 'Runs' },
		{ key: 'dbt_seconds', label: 'dbt (s)', fmt: 'num1' },
		{ key: 'dbt_min', label: 'Min', fmt: 'num1' },
		{ key: 'dbt_max', label: 'Max', fmt: 'num1' },
		{ key: 'model_seconds', label: 'Models (s)', fmt: 'num1' },
		{ key: 'test_seconds', label: 'Tests (s)', fmt: 'num1' },
		{ key: 'export_seconds', label: 'Export (s)', fmt: 'num1' },
		{ key: 'mem_used_gb', label: 'Memory (GB)', fmt: 'num1' },
		{ key: 'cpu_pct_peak', label: 'CPU peak (%)' }
	]}
/>

<h2>The platforms</h2>
<div class="table-wrap">
	<table>
		<thead>
			<tr><th>Platform</th><th>Status</th><th>Hot storage</th><th>Compute</th><th>Why it is here</th></tr>
		</thead>
		<tbody>
			{#each PLATFORMS as p (p.name)}
				<tr><th scope="row">{p.name}</th><td>{p.status}</td><td>{p.hot}</td><td>{p.compute}</td><td>{p.why}</td></tr>
			{/each}
		</tbody>
	</table>
</div>

<h2>How it is measured</h2>
<p>
	The pipeline is its own, separate from the lab’s data sources: TPC-H’s orders, order lines, customers and suppliers, generated by
	DuckDB at a chosen scale factor, so the same run can be repeated at ten or a hundred times the size. It uses TPC-H’s data and one of
	its queries, and is not a TPC-H benchmark result. A run counts only if every test passes; the curated files are then written, and
	the run’s record (the machine, and the time of every model and test) is saved next to them. Each platform works in its own folders
	of the two buckets, so no platform reads another’s files:
</p>
<pre><code>{LAYOUT}</code></pre>
<p>
	In dbt, each platform is a target in <code>profiles.yml</code>. The models don’t change between targets; where the SQL dialects
	differ, for example reading a raw file from S3 or writing the curated parquet, a macro is dispatched per adapter. In Dagster, the
	benchmark is one job, and each platform is a partition of its assets: raw files, the dbt build, the curated files.
</p>
<p>
	Every run is a fresh Hugging Face Jobs container with the same hardware, in the AWS region of the buckets, so the platforms differ
	and the machine does not. ClickHouse runs as a server inside the same container. The time that counts is dbt’s own, from the first
	raw read to the last curated file, without the orchestrator around it. The container records its limits before the run and, every
	second, what the run uses of them.
</p>

<h2>Next</h2>
<ul class="list">
	{#each NEXT as n (n.name)}
		<li><strong>{n.name}</strong>: {n.what}</li>
	{/each}
</ul>

<style>
	.lede {
		font-size: 1.05rem;
		max-width: 48rem;
	}
	p,
	.list li,
	.findings li {
		max-width: 48rem;
	}
	.list li,
	.findings li {
		margin-bottom: 0.6rem;
	}
	.callout {
		margin: 1.25rem 0;
		padding: 0.9rem 1.1rem;
		border: 1px solid var(--border);
		border-left: 3px solid var(--accent);
		border-radius: 8px;
		background: var(--surface);
		max-width: 48rem;
	}
	.callout strong {
		display: block;
		margin-bottom: 0.25rem;
	}
	.kpis {
		display: flex;
		flex-wrap: wrap;
		gap: 1rem 2.5rem;
		margin: 1.25rem 0;
	}
	pre {
		max-width: 48rem;
		overflow-x: auto;
		padding: 0.75rem 1rem;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--surface);
		font-size: 0.8rem;
	}
	.table-wrap {
		overflow-x: auto;
		margin: 1rem 0 1.5rem;
	}
	table {
		border-collapse: collapse;
		font-size: 0.9rem;
		min-width: 40rem;
	}
	th,
	td {
		text-align: left;
		vertical-align: top;
		padding: 0.5rem 0.75rem;
		border-bottom: 1px solid var(--border);
	}
	thead th {
		color: var(--muted);
		font-weight: 500;
	}
	tbody th {
		font-weight: 600;
		white-space: nowrap;
	}
</style>
