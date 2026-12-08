<script>
	// Data Platforms Compared: one TPC-H pipeline, raw to curated, on several platforms (hot storage + compute;
	// cold storage is always the Hugging Face S3 buckets), measured on Hugging Face Jobs only: the same
	// hardware every run, so the platforms are what differs (no runtime comparison: the article is about platforms).
	// It weighs speed against what each platform's extra layer adds (tables that persist, readers, history).
	// The numbers come from the runs' records (sources/data-platforms/, read by +page.js); the prose quotes
	// them from findings.json and steps.json, so it follows the data when runs are added, but re-read it after
	// a new scale or platform. The pipeline: dbt/models/data-platforms/, dagster/data_lab_dagster/platforms.py
	// and iceberg.py, data-platforms/run.sh (data-platforms/README.md).
	import Chart from '#lib/Chart.svelte';
	import DataTable from '#lib/DataTable.svelte';
	import Logo from '#lib/Logo.svelte';
	import PageTitle from '#lib/PageTitle.svelte';
	import { barChart } from '#lib/charts.js';
	import { objects } from '#lib/data.js';
	import { format } from '#lib/format.js';

	let { data } = $props();
	const f = $derived(objects(data.findings)[0]);
	/** What goes in and what comes out at sf1 (sizes.json). */
	const z = $derived(objects(data.sizes)[0]);
	/** Average seconds per step, by platform label (steps.json), fastest platform first. */
	const steps = $derived(objects(data.steps));
	/** Median seconds raw to curated, by platform label. */
	const total = $derived(Object.fromEntries(objects(data.dbt_time).map((r) => [r.platform, r.seconds])));

	/** The fastest and the slowest platform's time, raw to curated. */
	const times = $derived(Object.values(total).filter((v) => v != null));

	/** @param {number | null | undefined} v */
	const s = (v) => (v == null ? '–' : `${format(v, 'num1')} s`);

	/**
	 * The platforms: hot storage + compute (cold storage is S3 for all of them), with what each adds.
	 * `logos` are STACK keys (src/lib/stack.js); `label` is the platform's name in the data.
	 */
	const PLATFORMS = [
		{
			label: 'DuckDB',
			logos: ['duckdb'],
			hot: 'None: tables live in memory for one run',
			compute: 'DuckDB (dbt-duckdb)',
			keeps: 'Only the curated parquet',
			readers: 'Readers of the curated parquet',
			history: 'None',
			runs: 'Nothing',
			why: 'The baseline. Reads raw from S3, builds and tests every model in memory, exports the curated parquet and keeps nothing else.'
		},
		{
			label: 'ClickHouse',
			logos: ['clickhouse'],
			hot: 'MergeTree tables on the machine’s disk, discarded after the run',
			compute: 'ClickHouse server started for the run (dbt-clickhouse)',
			keeps: 'Only the curated parquet (a deployed server would keep its tables)',
			readers: 'Readers of the curated parquet',
			history: 'None',
			runs: 'Nothing here; a deployed server otherwise',
			why: 'A different engine on the same terms as in-memory DuckDB: no deployed instance; reads and writes S3 with its s3() function.'
		},
		{
			label: 'DuckLake',
			logos: ['ducklake'],
			hot: 'DuckLake: catalog in Postgres (Neon, us-east-2), data as parquet in S3',
			compute: 'DuckDB (dbt-duckdb)',
			keeps: 'Every table, as parquet in S3',
			readers: 'Any DuckDB with the catalog',
			history: 'Snapshots and time travel',
			runs: 'A Postgres catalog',
			why: 'What the lab runs today. Tables persist between runs, with snapshots and time travel, and anyone with the catalog can query them.'
		},
		{
			label: 'DuckLake + Iceberg',
			logos: ['ducklake', 'iceberg'],
			hot: 'DuckLake, and Iceberg metadata for every table, listing DuckLake’s own files',
			compute: 'DuckDB, then PyIceberg for the metadata',
			keeps: 'Every table, as parquet in S3',
			readers: 'Any DuckDB with the catalog, and any Iceberg engine: Spark, Trino, Snowflake, PyIceberg',
			history: 'DuckLake’s snapshots, and Iceberg’s own',
			runs: 'A Postgres database, holding both catalogs',
			why: 'DuckLake stays the writer; Iceberg readers read the same files. Nothing is copied: only Iceberg’s metadata is written.'
		},
		{
			label: 'Snowflake',
			logos: ['snowflake'],
			hot: 'Snowflake tables (its own storage, on AWS)',
			compute: 'An XSMALL Snowflake warehouse on AWS us-east-1 (dbt-snowflake)',
			keeps: 'Every table, in Snowflake’s storage',
			readers: 'Anyone with a Snowflake role',
			history: 'Time Travel: 1 day on Standard, up to 90 on Enterprise',
			runs: 'Nothing to run; billed per second of warehouse and per TB stored',
			why: 'The managed warehouse, in the region of the buckets. It cannot use the Hugging Face S3 endpoint, so the raw files go in and the marts come out through its internal stages, and that copying counts in its time.'
		}
	];

	/** The steps of the pipeline, in order, as steps.json names them. */
	const STEPS = [
		{
			name: 'Copy raw into Snowflake',
			what: 'Snowflake only: the six raw files copied from the bucket into its internal stage, since it cannot read the Hugging Face S3 endpoint.'
		},
		{
			name: 'Read raw, staging',
			what: 'The six raw parquet files read from S3, typed and renamed: one staging table each.'
		},
		{ name: 'Wide table', what: 'Every order line joined to its order, customer, nation and region: 6 million rows.' },
		{ name: 'Marts', what: 'Four aggregates of the wide table: pricing, revenue by nation and month, customers, suppliers.' },
		{ name: 'Tests', what: '23 tests: unique and non-null keys, relationships, accepted values, and revenue reconciling across the marts.' },
		{ name: 'Export to curated', what: 'The four marts written to the curated bucket as parquet (on Snowflake, unloaded to its stage, then copied to the bucket).' },
		{ name: 'Publish as Iceberg', what: 'Iceberg metadata for every table, pointing at DuckLake’s files.' }
	];

	/** The capabilities each platform adds, row by row, against its time. @type {{key: 'keeps' | 'readers' | 'history' | 'runs', label: string}[]} */
	const ADDS = [
		{ key: 'keeps', label: 'Tables after the run' },
		{ key: 'readers', label: 'Who can query them' },
		{ key: 'history', label: 'History' },
		{ key: 'runs', label: 'To keep running' }
	];

	/** Where each platform's files go, in the raw and curated buckets. */
	const LAYOUT = [
		's3://data-lab-raw/data-platforms/<platform>/tpch/sf<scale>/<table>.parquet',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/mart/<mart>.parquet',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/runs/<run>.json',
		's3://data-lab-curated/data-platforms/ducklake_iceberg/tpch/sf<scale>/iceberg/   (Iceberg metadata)'
	].join('\n');

	/** Still to measure. */
	const NEXT = [
		{ name: 'Snowflake, loaded', what: 'COPY INTO typed tables instead of querying the staged files, and a larger warehouse, with what each costs.' },
		{ name: 'Scale', what: 'the same runs at sf10 and sf100, until a platform no longer fits the machine.' },
		{ name: 'Re-runs', what: 'nothing changed, and one new snapshot: where persisted tables such as DuckLake’s should pay off.' },
		{ name: 'DuckLake’s catalog', what: 'in the region of the buckets: it is in Postgres in us-east-2 today, a region away from its data.' },
		{ name: 'Cost', what: 'per run (compute minutes, requests) and per month at rest (catalog, stored tables).' }
	];
</script>

<PageTitle />

<p class="lede">
	A data platform is three things: cold storage for the files that come in and go out, hot storage for the tables in between, and
	compute to turn one into the other. This article runs one pipeline, from raw files to curated parquet, on five platforms, and
	weighs two things for each: how fast it gets there, and what its extra layer adds on the way. The platforms take from
	{s(Math.min(...times))} to {s(Math.max(...times))}.
</p>

<div class="io">
	<div class="io-card">
		<p class="io-label">In</p>
		<p class="io-value">{z.raw_gb} GB</p>
		<p class="io-detail">
			Raw parquet: {z.raw_files} files, {format(z.raw_rows / 1e6, 'num1')} million rows of TPC-H at scale factor 1
		</p>
	</div>
	<div class="io-card">
		<p class="io-label">Out</p>
		<p class="io-value">{z.curated_gb} GB</p>
		<p class="io-detail">
			Curated parquet: {z.curated_files} marts, {format(z.curated_rows, 'num0')} rows ({z.curated_mb_min}–{z.curated_mb_max} MB,
			depending on the engine that writes them)
		</p>
	</div>
</div>
<p>
	Cold storage stays the same throughout: the raw files and the curated parquet are in S3 (the Hugging Face buckets the lab already
	uses, in AWS us-east-1). What changes is the hot storage and the compute in the middle. The code is the same as well: one dbt
	project and one Dagster job, with each platform a dbt target rather than a copy.
</p>

<aside class="callout">
	<strong>First results: TPC-H at scale factor 1, {f.runs} runs on {f.platforms} platforms, last on {f.last_run}.</strong>
	Three runs per platform, each in a fresh container on the same hardware: {f.cpus} CPUs and {f.memory_gb} GB ({f.cpu_model}),
	in the cloud region of the buckets (Snowflake’s compute is its own warehouse, in the same region). Larger scales, re-runs and cost
	are still to come.
</aside>

<div class="kpis">
	{#each PLATFORMS as p (p.label)}
		<div class="kpi" class:pending={total[p.label] == null}>
			<p class="kpi-title">
				{#each p.logos as key (key)}<Logo {key} size={18} />{/each}
				{p.label}
			</p>
			<p class="kpi-value">{total[p.label] == null ? 'Not run yet' : s(total[p.label])}</p>
		</div>
	{/each}
</div>

<h2>Where the time goes</h2>
<p>
	The pipeline is the same five steps on every platform, with one more on the platform that publishes Iceberg, and one on
	Snowflake, which has to copy the raw files in first. Each step adds its own share: on average, over three runs at scale factor 1, in seconds summed over its models or tests. dbt runs four at a time, so a
	platform’s steps add up to more than its time from raw to curated.
</p>
<div class="table-wrap">
	<table class="steps">
		<thead>
			<tr>
				<th>Step</th>
				<th>What happens</th>
				{#each steps as row (row.platform)}
					<th class="num">{row.platform}</th>
				{/each}
			</tr>
		</thead>
		<tbody>
			{#each STEPS as step (step.name)}
				<tr>
					<th scope="row">{step.name}</th>
					<td>{step.what}</td>
					{#each steps as row (row.platform)}
						<td class="num">{row[step.name] ? s(row[step.name]) : '–'}</td>
					{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p>
	Reading the raw files and building the staging tables is most of the work in memory ({s(f.duckdb_staging)}) and on ClickHouse
	({s(f.clickhouse_staging)}, which copies each file into its own tables first). On DuckLake it takes {s(f.ducklake_staging)},
	because each staging table is also written back to S3 and recorded in the catalog, and persisting is what separates the platforms
	from there on: in memory, the marts and tests take seconds ({s(f.duckdb_models)} for every model, {s(f.duckdb_tests)} for every test); on
	DuckLake every model is an upload ({s(f.ducklake_models)}) and every test a download ({s(f.ducklake_tests)}).
	{#if f.iceberg_publish != null}
		Publishing as Iceberg adds one more step, {s(f.iceberg_publish)}, for metadata alone: it copies no data, but every table
		is a commit to a catalog.
	{/if}
</p>
<div class="panel">
	<Chart
		name="data-platforms-steps"
		data={data.steps}
		label="Seconds per step of the pipeline, raw to curated, TPC-H sf1, by platform (average of 3 runs, summed over models or tests)"
		height={260}
		option={barChart(data.steps, { xName: 'Seconds per step (average of 3 runs, summed over dbt’s nodes)', fmt: 'num0', unit: ' s' })}
	/>
</div>

<h2>From raw to curated data in S3</h2>
<p>
	The median time from the first raw read to the last curated file, at scale factor 1: about 6 million order lines through six
	staging tables, one wide table, four marts and 23 tests, and the Iceberg metadata where there is any. This is the time a run
	waits for; the steps above overlap within it.
</p>
<div class="panel">
	<Chart
		name="data-platforms-dbt-time"
		data={data.dbt_time}
		label="Median time, raw to curated, TPC-H sf1, by platform"
		height={220}
		option={barChart(data.dbt_time, { xName: 'Seconds, raw to curated (median of 3 runs)', fmt: 'num0', unit: ' s' })}
	/>
</div>

<h2>What the extra layers add</h2>
<p>
	Speed is half of it. In memory, nothing survives the run but the curated files, which is all a pipeline that rebuilds from raw
	every time needs. Each layer on top costs time and buys something: tables that outlive the run, more readers for them, and a
	history to go back to.
</p>
<div class="table-wrap">
	<table class="adds">
		<thead>
			<tr>
				<th></th>
				{#each PLATFORMS as p (p.label)}
					<th>
						<span class="logos">{#each p.logos as key (key)}<Logo {key} size={18} />{/each}</span>
						{p.label}
					</th>
				{/each}
			</tr>
		</thead>
		<tbody>
			<tr>
				<th scope="row">Raw to curated</th>
				{#each PLATFORMS as p (p.label)}
					<td class="time">{total[p.label] == null ? 'Not run yet' : s(total[p.label])}</td>
				{/each}
			</tr>
			{#each ADDS as row (row.key)}
				<tr>
					<th scope="row">{row.label}</th>
					{#each PLATFORMS as p (p.label)}
						<td>{p[row.key]}</td>
					{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>

<h2>Findings</h2>
<ol class="findings">
	<li>
		<strong>Nothing beats keeping it all in memory, at this size.</strong> In-memory DuckDB read the raw files once, built and tested
		everything in RAM and wrote the curated parquet in {s(f.duckdb)}, using {f.duckdb_mem} GB. It is the fastest, and it adds nothing:
		no table to query afterwards, no history.
	</li>
	<li>
		<strong>Persisted tables cost {f.ducklake_vs_duckdb}× the time, {s(f.ducklake_adds)} more.</strong> DuckLake took {s(f.ducklake)}.
		Every table it builds is written to S3 as parquet and registered in its Postgres catalog, and every test reads it back. It used
		the least memory ({f.ducklake_mem} GB), because the data lives in storage, not RAM. What the extra seconds buy is every table,
		staging to marts, kept after the run, with snapshots and time travel, for anyone with the catalog to query; re-runs, where that
		should pay back, are next.
	</li>
	{#if f.iceberg != null}
		<li>
			<strong>Iceberg readers cost per table, not per row.</strong> Publishing every DuckLake table as Iceberg took
			{s(f.iceberg_publish)} for {f.iceberg_tables} tables, and the whole run {s(f.iceberg)} against DuckLake’s {s(f.ducklake)}. No
			data is copied: DuckLake’s parquet files carry the column ids Iceberg expects, so each Iceberg table lists the same files and
			only its metadata is written. That makes the cost a fixed price per table, a few round trips to the catalog and a few small
			files in S3: the order lines ({format(f.iceberg_lineitem_rows, 'num0')} rows) took {s(f.iceberg_lineitem_s)}, the five
			regions {s(f.iceberg_region_s)}. Ten times the data would cost about the same; ten times the tables would not. For that, Spark,
			Trino, Snowflake or PyIceberg can read the same tables without DuckDB, from a catalog in the same Postgres database.
		</li>
	{/if}
	<li>
		<strong>ClickHouse is close behind, and works harder for it.</strong> {s(f.clickhouse)}, {f.clickhouse_vs_duckdb}× DuckDB’s, with
		the CPUs busier (peak {f.clickhouse_cpu}% against {f.duckdb_cpu}%) and more memory ({f.clickhouse_mem} GB). A server takes its
		queries over HTTP and keeps its tables on disk, where DuckDB runs inside the dbt process. Here it adds as little as DuckDB in
		memory, since the server goes when the run ends; a deployed one would keep its tables, at the cost of running it.
	</li>
	{#if f.snowflake != null}
		<li>
			<strong>Snowflake is the slowest here, and the container barely works.</strong> {s(f.snowflake)}, {f.snowflake_vs_duckdb}×
			DuckDB’s: {s(f.snowflake_dbt)} of dbt, and {s(f.snowflake_in)} copying the raw files into its stage and {s(f.snowflake_out)}
			copying the marts out. Snowflake reads and writes S3-compatible storage only at endpoints its support has enabled, and the
			Hugging Face one is not, so a managed warehouse can’t simply use any S3. Most of its time goes into staging, where it reads
			each staged parquet file as one variant per row and casts every column, on the smallest warehouse. The container sends SQL
			and waits; the work, and the bill, are Snowflake’s, per second of warehouse. What it adds is the most: tables in managed
			storage, Time Travel, roles and grants, and nothing to run.
		</li>
	{/if}
	<li>
		<strong>The same SQL is not the same everywhere.</strong> In ClickHouse, a column alias shadows the column it is named after, so
		<code>sum(revenue) as revenue</code> turned a later <code>sum(revenue * (1 + tax))</code> into an aggregate of an aggregate; the
		fix is the rule that applies anyway, never naming an aggregate after its column (<code>sum_revenue</code>). And ClickHouse’s cast
		to decimal truncates where DuckDB’s rounds: the reconciliation test caught 10,000 customer totals drifting apart, so every total
		is now rounded before its cast. One dbt project ran on every platform, with two macros for what differs (reading and writing
		S3) and these two fixes.
	</li>
</ol>

<h2>All results</h2>
<p>
	Medians over the runs. Raw to curated is dbt’s time, plus the Iceberg publish and Snowflake’s stage copies where there are any. Model and test seconds are summed
	over dbt’s nodes, which run four at a time. Memory is what the run added to the container’s use; CPU peak is a share of its
	{f.cpus} CPUs.
</p>
<DataTable
	name="data-platforms-results"
	table={data.results}
	rows={Infinity}
	columns={[
		{ key: 'platform', label: 'Platform' },
		{ key: 'scale', label: 'Scale' },
		{ key: 'runs', label: 'Runs' },
		{ key: 'seconds', label: 'Raw to curated (s)', fmt: 'num1' },
		{ key: 'seconds_min', label: 'Min', fmt: 'num1' },
		{ key: 'seconds_max', label: 'Max', fmt: 'num1' },
		{ key: 'dbt_seconds', label: 'dbt (s)', fmt: 'num1' },
		{ key: 'publish_seconds', label: 'Iceberg (s)', fmt: 'num1' },
		{ key: 'stage_seconds', label: 'Stage copies (s)', fmt: 'num1' },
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
			<tr><th>Platform</th><th>Hot storage</th><th>Compute</th><th>Why it is here</th></tr>
		</thead>
		<tbody>
			{#each PLATFORMS as p (p.label)}
				<tr>
					<th scope="row">
						<span class="named">{#each p.logos as key (key)}<Logo {key} size={18} />{/each}{p.label}</span>
						{#if total[p.label] == null}<span class="status">Not run yet</span>{/if}
					</th>
					<td>{p.hot}</td>
					<td>{p.compute}</td>
					<td>{p.why}</td>
				</tr>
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
	differ, for example reading a raw file from S3 or writing the curated parquet, a macro is dispatched per adapter. DuckLake + Iceberg
	is DuckLake’s target with its own schema, followed by one more step: PyIceberg writes an Iceberg table for each DuckLake table,
	listing DuckLake’s files, in an Iceberg catalog kept in the same Postgres database, and checks its row count against DuckLake’s.
	One setting differs from DuckLake’s: DuckLake keeps a small table’s rows in its catalog rather than in a file, which Iceberg
	cannot list, so that schema writes every table to a file. In
	Dagster, the benchmark is one job, and each platform is a partition of its assets: raw files, the dbt build, the curated files.
</p>
<p>
	Every run is a fresh Hugging Face Jobs container with the same hardware, in the AWS region of the buckets, so the platforms differ
	and the machine does not. ClickHouse runs as a server inside the same container. The time that counts is from the first raw read
	to the last curated file, without the orchestrator around it. The container records its limits before the run and, every second,
	what the run uses of them. Snowflake does its work on an XSMALL warehouse in the same region, so for it the container’s use is only
	dbt’s; its copies between the buckets and its internal stages count in its time, on the same terms as every other platform’s
	reading and writing of the buckets.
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
	.io {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(14rem, 1fr));
		gap: 1rem;
		max-width: 48rem;
		margin: 1.25rem 0;
	}
	.io-card {
		padding: 0.9rem 1.1rem;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--surface);
	}
	.io-card p {
		margin: 0;
	}
	.io-label {
		color: var(--muted);
		font-size: 0.875rem;
		font-weight: 600;
		text-transform: uppercase;
		letter-spacing: 0.04em;
	}
	.io-value {
		font-size: 1.75rem;
		font-weight: 600;
		font-variant-numeric: tabular-nums;
	}
	.io-detail {
		color: var(--muted);
		font-size: 0.875rem;
		margin-top: 0.2rem !important;
	}
	.kpis {
		display: flex;
		flex-wrap: wrap;
		gap: 1rem 2.25rem;
		margin: 1.25rem 0 1.5rem;
	}
	.kpi {
		min-width: 9.5rem;
	}
	.kpi p {
		margin: 0;
	}
	.kpi-title {
		display: flex;
		align-items: center;
		gap: 0.35rem;
		color: var(--muted);
		font-size: 0.875rem;
	}
	.kpi-value {
		font-size: 1.75rem;
		font-weight: 600;
		font-variant-numeric: tabular-nums;
	}
	.kpi.pending .kpi-value {
		color: var(--muted);
		font-size: 1rem;
		font-weight: 500;
		padding-top: 0.6rem;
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
	.num {
		text-align: right;
		white-space: nowrap;
		font-variant-numeric: tabular-nums;
	}
	.steps {
		min-width: 0;
	}
	.steps td:nth-child(2) {
		min-width: 12rem;
		font-size: 0.85rem;
		color: var(--muted);
	}
	.adds thead th {
		min-width: 9rem;
	}
	.adds .time {
		font-weight: 600;
		font-variant-numeric: tabular-nums;
	}
	.logos,
	.named {
		display: inline-flex;
		align-items: center;
		gap: 0.35rem;
	}
	.adds .logos {
		display: flex;
		margin-bottom: 0.25rem;
	}
	.status {
		display: block;
		margin-top: 0.2rem;
		color: var(--muted);
		font-size: 0.8rem;
		font-weight: 400;
	}
</style>
