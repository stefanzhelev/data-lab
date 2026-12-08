<script>
	// Data Platforms Compared: a placeholder with the benchmark's plan. The pipeline: dbt/models/data-platforms/,
	// dagster/data_lab_dagster/platforms.py, .github/workflows/data-platforms.yml (data-platforms/README.md). A platform is cold storage (S3, fixed:
	// the Hugging Face buckets data-lab-raw and data-lab-curated) + hot storage + compute; only the last two
	// vary. Replace the plan sections with results as the runs come in; the code lives in data-platforms/.
	import PageTitle from '#lib/PageTitle.svelte';

	/** The candidates: hot storage + compute. Cold storage is S3 for all of them. */
	const PLATFORMS = [
		{
			name: 'DuckDB, in memory',
			hot: 'None: tables live in memory for one run',
			compute: 'DuckDB (dbt-duckdb, :memory:)',
			why: 'The baseline. Reads raw from S3, builds and tests every model in memory, exports the curated parquet and throws the rest away.'
		},
		{
			name: 'DuckLake',
			hot: 'DuckLake: catalog in Postgres (Neon), data as parquet in S3',
			compute: 'DuckDB (dbt-duckdb, --target lake)',
			why: 'What the lab runs today. Tables persist between runs, with snapshots and time travel, and anyone with the catalog can query them.'
		},
		{
			name: 'DuckLake, published as Iceberg',
			hot: 'DuckLake, as above, plus Iceberg metadata for its tables',
			compute: 'DuckDB',
			why: 'A variant of DuckLake: what it costs to keep DuckLake as the writer and give Iceberg readers (Spark, Trino, Snowflake) the same tables.'
		},
		{
			name: 'ClickHouse, ephemeral',
			hot: 'MergeTree tables on the runner’s disk, discarded after the run',
			compute: 'ClickHouse server in a container (dbt-clickhouse)',
			why: 'A different engine on the same terms as in-memory DuckDB: no deployed instance, started for the run, reads and writes S3 with its s3() function.'
		},
		{
			name: 'Snowflake',
			hot: 'Snowflake tables (its own storage, on AWS)',
			compute: 'A Snowflake warehouse on AWS us-east-1 (dbt-snowflake)',
			why: 'The managed warehouse, in the region of the Hugging Face buckets. Reads and writes them through S3-compatible stages; the runner only sends the SQL.'
		}
	];

	/** Where each platform's files go, in the raw and curated buckets. */
	const LAYOUT = [
		's3://data-lab-raw/data-platforms/<platform>/tpch/sf<scale>/<table>.parquet',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/mart/<mart>.parquet',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/runs/<run>.json'
	].join('\n');

	/** Where the runs execute. */
	const COMPUTE = [
		{
			name: 'GitHub Actions',
			role: 'Primary: every result on the page',
			note: 'Same runner class each time, scripted, with public logs anyone can check. Docker is there for ClickHouse. Each log records what the runner has (CPU, RAM, disk) and, sampled every second, what the run used of it. Shared runners are noisy, so each run is repeated on a fresh runner and the median reported.'
		},
		{
			name: 'Hugging Face Jobs',
			role: 'Second: the effect of data locality',
			note: 'Runs next to the Hugging Face S3 buckets the raw and curated data live in, on hardware chosen per job and billed by the second. The headline metrics only.'
		},
		{
			name: 'Laptop',
			role: 'Development, not compared',
			note: 'Where the code is written and checked. Its numbers depend on the machine, the network and what else is running, so they are not reproducible.'
		}
	];

	/** What is measured, per platform and compute location. */
	const METRICS = [
		{ name: 'Raw to curated, end to end', what: 'Wall time from the first raw read to the last curated parquet written: the headline.' },
		{ name: 'Time per phase', what: 'Read raw, transform, test, export curated; per model from dbt’s run_results.json, which every adapter writes.' },
		{ name: 'Setup time', what: 'Before the first query: install, image pull, server start, catalog attach.' },
		{ name: 'Re-run time', what: 'Nothing changed, and one new snapshot: where persisted hot storage should earn its keep.' },
		{ name: 'Scaling', what: 'The same pipeline on 1×, 10× and 100× the synthetic orders data, until it no longer fits the runner.' },
		{ name: 'Peak memory and CPU', what: 'Resident memory and CPU use of the run, and how close it comes to the runner’s limit.' },
		{ name: 'Data moved', what: 'Bytes and requests to and from S3 (and R2): the cost of the network, and egress fees.' },
		{ name: 'Cost', what: 'Per run (compute minutes, requests, egress) and per month at rest (catalog, stored tables).' },
		{ name: 'Parity', what: 'The gate before any number counts: every test passes, and each curated file has the same rows and the same hash of its sorted rows on every platform.' },
		{ name: 'Portability', what: 'Lines of platform-specific SQL and macros each platform needs, and how mature its dbt adapter is.' },
		{ name: 'Variance', what: 'Spread across repeated runs, so a difference is only called a difference when it is larger than the noise.' },
		{ name: 'After the run', what: 'What the hot storage gives readers: ad hoc queries, time travel, concurrent writers, other engines.' }
	];
</script>

<PageTitle />

<aside class="callout">
	<strong>In progress.</strong>
	This page is the plan. Results replace it as the runs come in.
</aside>

<p class="lede">
	A data platform is three things: cold storage for the files that come in and go out, hot storage for the tables in between, and
	compute to turn one into the other. This article runs one pipeline, from raw files to curated parquet, on several platforms and
	compares them.
</p>
<p>
	Cold storage stays the same throughout: the raw files and the curated parquet are in S3 (the Hugging Face buckets the lab already
	uses). What changes is the hot storage and the compute in the middle. The code is the same as well: one dbt project and one Dagster
	job, with each platform a target rather than a copy.
</p>

<h2>The platforms</h2>
<div class="table-wrap">
	<table>
		<thead>
			<tr><th>Platform</th><th>Hot storage</th><th>Compute</th><th>Why it is here</th></tr>
		</thead>
		<tbody>
			{#each PLATFORMS as p (p.name)}
				<tr><th scope="row">{p.name}</th><td>{p.hot}</td><td>{p.compute}</td><td>{p.why}</td></tr>
			{/each}
		</tbody>
	</table>
</div>

<h2>The pipeline</h2>
<p>
	The pipeline is its own, separate from the lab’s data sources: TPC-H’s orders, order lines, customers and suppliers, generated by
	DuckDB at a chosen scale factor (1 is about 6 million order lines), so the same run can be repeated at ten or a hundred times the
	size. Six staging tables, one wide table of order lines, four marts and 25 tests, the same on every platform. It uses TPC-H’s data
	and one of its queries, and is not a TPC-H benchmark result.
</p>
<p>
	Each platform works in its own folders of the two buckets, so no platform reads another’s files:
</p>
<pre><code>{LAYOUT}</code></pre>

<h2>Where the runs execute</h2>
<ul class="list">
	{#each COMPUTE as c (c.name)}
		<li><strong>{c.name}</strong> — {c.role}. {c.note}</li>
	{/each}
</ul>

<h2>What is measured</h2>
<div class="table-wrap">
	<table>
		<thead>
			<tr><th>Metric</th><th>How</th></tr>
		</thead>
		<tbody>
			{#each METRICS as m (m.name)}
				<tr><th scope="row">{m.name}</th><td>{m.what}</td></tr>
			{/each}
		</tbody>
	</table>
</div>

<h2>One codebase, many platforms</h2>
<p>
	In dbt, each platform is a target in <code>profiles.yml</code>: DuckDB in memory, DuckLake, ClickHouse and Snowflake. The models don’t change between targets. Where the SQL dialects
	differ, for example reading a raw file from S3 or writing the curated parquet, a macro is dispatched per adapter
	(<code>duckdb__</code>, <code>clickhouse__</code>). The tests are the same on every platform.
</p>
<p>
	In Dagster, the benchmark is one job of its own, and each platform is a partition of its assets: raw files, the dbt build with
	<code>--target</code> set by the partition, and the curated files. The asset graph stays one graph, and Dagster shows each
	platform’s runs side by side. The time that counts is dbt’s own, from the first raw read to the last curated file: the Dagster
	step around it also logs every dbt event to its run history, which on a laptop took far longer than the build itself, so it is
	recorded apart as overhead.
</p>

<style>
	.lede {
		font-size: 1.05rem;
		max-width: 48rem;
	}
	p,
	.list li {
		max-width: 48rem;
	}
	.list li {
		margin-bottom: 0.5rem;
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
