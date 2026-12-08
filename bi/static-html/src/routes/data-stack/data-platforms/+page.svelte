<script>
	// Data Platforms Compared: one TPC-H pipeline, raw to curated, on several platforms (hot storage + compute;
	// cold storage is always the Hugging Face S3 buckets), run on GitHub Actions and Hugging Face Jobs.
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
	Three runs per platform on GitHub Actions and on Hugging Face Jobs, each on a fresh machine. Snowflake, larger scales, re-runs and
	cost are still to come.
</aside>

<div class="kpis">
	<BigValue title="DuckDB in memory, GitHub Actions" value={f.duckdb_gha} fmt="num1" suffix=" s" />
	<BigValue title="DuckLake, GitHub Actions" value={f.ducklake_gha} fmt="num1" suffix=" s" />
	<BigValue title="DuckLake, Hugging Face Jobs" value={f.ducklake_hf} fmt="num1" suffix=" s" />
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
		label="Median dbt time, raw to curated, TPC-H sf1, by platform and where it ran"
		height={240}
		option={barChart(data.dbt_time, { grouped: true, xName: 'Seconds (median of 3 runs)', fmt: 'num0', unit: ' s' })}
	/>
</div>

<h2>Findings</h2>
<ol class="findings">
	<li>
		<strong>Persisted tables cost time when storage is far away.</strong> DuckLake took {f.ducklake_gha} s on GitHub Actions,
		{f.ducklake_vs_duckdb_gha}× in-memory DuckDB’s {f.duckdb_gha} s. Every table it builds is written to S3 as parquet, with its
		catalog in Postgres, and every test reads it back: its tests alone took {f.ducklake_tests_gha} s, against {f.duckdb_tests_gha} s in
		memory. That is the price of tables that outlive the run; re-runs, where it should pay back, are next.
	</li>
	<li>
		<strong>Being next to the data matters most for DuckLake.</strong> On Hugging Face Jobs, which run in AWS us-east-1 beside the
		buckets, DuckLake took {f.ducklake_hf} s: {f.ducklake_gha_vs_hf}× faster than on GitHub’s runners, which run on Azure. In-memory
		DuckDB reads the raw files once and barely noticed where it ran ({f.duckdb_gha} s and {f.duckdb_hf} s).
	</li>
	<li>
		<strong>ClickHouse needs more CPUs to catch up.</strong> It took {f.clickhouse_gha} s on GitHub’s 4 CPUs, which it kept almost
		fully busy, and {f.clickhouse_hf} s on Hugging Face’s 8. At this size, in-memory DuckDB is still faster on both.
	</li>
	<li>
		<strong>The orchestrator costs more than the work.</strong> The Dagster step around dbt took {f.overhead_min}–{f.overhead_max} s
		longer than dbt itself, mostly writing every dbt event to its run history in Postgres. The times here are dbt’s own; the
		overhead is recorded apart.
	</li>
	<li>
		<strong>GitHub Actions does not give you the same machine twice.</strong> Its {f.gha_runs} runs landed on
		{f.gha_cpu_models} different CPU models; Hugging Face Jobs gave every run the same one, and much tighter ranges (see the table).
		Results from shared runners need repeats, medians and the CPU model next to them.
	</li>
	<li>
		<strong>The same SQL is not the same everywhere.</strong> In ClickHouse, a column alias shadows the column it is named after, so
		<code>sum(revenue) as revenue</code> turned a later <code>sum(revenue * (1 + tax))</code> into an aggregate of an aggregate; the
		fix is the rule that applies anyway, never naming an aggregate after its column (<code>sum_revenue</code>). And ClickHouse’s cast
		to decimal truncates where DuckDB’s rounds: the reconciliation test caught 10,000 customer totals drifting apart, so every total
		is now rounded before its cast.
	</li>
</ol>

<h2>All results</h2>
<p>
	Medians over the runs. Model and test seconds are summed over dbt’s nodes, which run four at a time, so they can add up to more than
	the dbt time. Memory is what the run added to the machine’s use; CPU peak is a share of all the machine’s CPUs (on Hugging Face
	Jobs, of the container’s limit).
</p>
<DataTable
	name="data-platforms-results"
	table={data.results}
	rows={Infinity}
	columns={[
		{ key: 'platform', label: 'Platform' },
		{ key: 'compute', label: 'Where' },
		{ key: 'scale', label: 'Scale' },
		{ key: 'runs', label: 'Runs' },
		{ key: 'dbt_seconds', label: 'dbt (s)', fmt: 'num1' },
		{ key: 'dbt_min', label: 'Min', fmt: 'num1' },
		{ key: 'dbt_max', label: 'Max', fmt: 'num1' },
		{ key: 'model_seconds', label: 'Models (s)', fmt: 'num1' },
		{ key: 'test_seconds', label: 'Tests (s)', fmt: 'num1' },
		{ key: 'export_seconds', label: 'Export (s)', fmt: 'num1' },
		{ key: 'step_seconds', label: 'Dagster step (s)' },
		{ key: 'mem_used_gb', label: 'Memory (GB)', fmt: 'num1' },
		{ key: 'cpu_pct_peak', label: 'CPU peak (%)' },
		{ key: 'cpus', label: 'CPUs' }
	]}
/>

<h3>The machines</h3>
<DataTable
	name="data-platforms-cpu-models"
	table={data.cpu_models}
	rows={Infinity}
	columns={[
		{ key: 'compute', label: 'Where' },
		{ key: 'cpu_model', label: 'CPU model' },
		{ key: 'runs', label: 'Runs' }
	]}
/>
<p class="note">
	GitHub Actions: the standard runner for public repositories, 4 CPUs and 16 GB. Hugging Face Jobs: the <code>cpu-upgrade</code>
	flavour, a container limited to 8 CPUs and 32 GB. Each log records what the machine has before the run and, every second, what
	the run uses of it; in a container, its own limits and use rather than the shared host’s.
</p>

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
	benchmark is one job, and each platform is a partition of its assets: raw files, the dbt build, the curated files. The same script
	runs it on GitHub Actions and on Hugging Face Jobs. The time that counts is dbt’s own, from the first raw read to the last curated
	file.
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
	.note {
		font-size: 0.85rem;
		color: var(--muted);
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
