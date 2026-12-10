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
	/** Median seconds per step, by platform label (steps.json), fastest platform first. */
	const steps = $derived(objects(data.steps));
	/** Median seconds raw to curated, by platform label. */
	const total = $derived(Object.fromEntries(objects(data.dbt_time).map((r) => [r.platform, r.seconds])));

	/** The fastest and the slowest platform's time, raw to curated. */
	const times = $derived(Object.values(total).filter((v) => v != null));

	/** @param {number | null | undefined} v */
	const s = (v) => (v == null ? '–' : `${format(v, 'num1')} s`);
	/** Dollars: two significant digits below a cent. @param {number | null | undefined} v */
	const usd = (v) => (v == null ? '–' : v === 0 ? '$0' : v < 0.01 ? `$${Number(v.toPrecision(2))}` : `$${format(v, 'num2')}`);
	/** Gigabytes. @param {number | null | undefined} v */
	const gb = (v) => (v == null ? '–' : v === 0 ? 'Nothing' : `${format(v, v < 1 ? 'num2' : 'num1')} GB`);

	/**
	 * A table's row for a platform at a scale, or {} when there is none.
	 * @param {Record<string, any>[]} rows
	 * @param {string} platform
	 * @param {number} scale
	 * @returns {Record<string, any>}
	 */
	const at = (rows, platform, scale) => rows.find((r) => r.platform === platform && r.scale === scale) ?? {};
	/** Raw to curated at each scale, with failures (scale.json); and the other measurements, by platform and scale. */
	const scaleRows = $derived(objects(data.scale));
	const parity = $derived(objects(data.parity));
	const kept = $derived(objects(data.kept));
	const reads = $derived(objects(data.reads));
	const sf = $derived(objects(data.snowflake));
	const catalog = $derived(objects(data.catalog));
	/** The scales measured, smallest first. BIG: the largest with at least three runs of every platform. */
	const scales = $derived([...new Set(scaleRows.map((r) => r.scale))].sort((a, b) => a - b));
	const BIG = 10;
	/** @param {string} platform @param {number} scale */
	const timeAt = (platform, scale) => {
		const r = at(scaleRows, platform, scale);
		if (r.seconds != null) return s(r.seconds);
		return r.failed_runs ? 'Did not finish' : 'Not run';
	};
	/** A read query's median seconds. @param {string} platform @param {number} scale @param {string} query */
	const readAt = (platform, scale, query) => reads.find((r) => r.platform === platform && r.scale === scale && r.query === query)?.seconds;
	/** Snowflake's variant: how it loads, its warehouse, the scale. @param {string} load @param {string} wh @param {number} scale */
	const sfAt = (load, wh, scale) => sf.find((r) => r.load_method === load && r.warehouse === wh && r.scale === scale) ?? {};

	/**
	 * The platforms: hot storage + compute (cold storage is S3 for all of them), with what each adds.
	 * `logos` are STACK keys (src/lib/stack.js); `label` is the platform's name in the data; `tag` says in a few
	 * words what sets it apart, under its name wherever the page lists the platforms (DuckDB In Memory and
	 * DuckDB share an engine and a logo, and differ in everything the tag says; ClickHouse In Memory, like
	 * DuckDB In Memory, keeps nothing after the run).
	 */
	const PLATFORMS = [
		{
			label: 'DuckDB In Memory',
			tag: 'Keeps nothing after the run',
			logos: ['duckdb'],
			hot: 'None: tables live in memory for one run',
			compute: 'DuckDB (dbt-duckdb)',
			keeps: 'Only the curated parquet',
			readers: 'Readers of the curated parquet',
			history: 'None',
			runs: 'Nothing',
			why: 'The baseline. Reads raw from S3, builds and tests every model in memory, exports the curated parquet and keeps nothing else: when the run ends, its tables are gone. DuckDB, without In Memory, is the same engine keeping every table in S3.',
			access: 'The bucket’s keys: whoever can read the curated folder reads every mart',
			format: 'Parquet in, parquet out; nothing in between to move',
			setup: 'A dbt target. Nothing to run or keep'
		},
		{
			label: 'ClickHouse In Memory',
			tag: 'A server per run, keeps nothing',
			logos: ['clickhouse'],
			hot: 'MergeTree tables on the machine’s disk, discarded after the run',
			compute: 'ClickHouse server started for the run (dbt-clickhouse)',
			keeps: 'Only the curated parquet (a deployed server would keep its tables)',
			readers: 'Readers of the curated parquet',
			history: 'None',
			runs: 'Nothing here; a deployed server otherwise',
			why: 'A different engine on the same terms as DuckDB In Memory: no deployed instance; reads and writes S3 with its s3() function.',
			access: 'Here, the bucket’s keys. A deployed server has users, roles, grants and row policies of its own',
			format: 'MergeTree, ClickHouse’s own, inside; parquet out',
			setup: 'A server started in the container, named collections for S3, and two SQL fixes (alias shadowing, decimal casts)'
		},
		{
			label: 'DuckDB',
			tag: 'Every table in S3, catalog file in S3',
			logos: ['duckdb'],
			hot: 'Every dbt model as parquet in S3 (dbt-duckdb’s external tables; order lines, orders and the wide table split by month), and a DuckDB file of views over them, the catalog, in S3 too',
			compute: 'DuckDB (dbt-duckdb)',
			keeps: 'Every table, as parquet in S3: one copy, replaced in place',
			readers: 'Any DuckDB that attaches the catalog file from S3, read only: every dbt model, for ad-hoc checks',
			history: 'None: the views come from the dbt project in git, so a lost catalog is rebuilt by a run',
			runs: 'Nothing: the catalog is a file in the bucket',
			why: 'Not DuckDB In Memory: the same engine, but every table outlives the run. A lake for one writer and many readers with no catalog server: each dbt model is written to S3 as parquet with a view over it, and after a passing run the DuckDB file of those views is uploaded as the catalog anyone can attach. That upload is the commit, and counts in its time.',
			access: 'The bucket’s keys, all or nothing, as with the curated parquet',
			format: 'Plain parquet, hive-partitioned; the catalog is a DuckDB file, so DuckDB is its only reader, but any engine reads the parquet',
			setup: 'A dbt target with a DuckDB file, a materialization that writes parquet and a view, and an upload after the run'
		},
		{
			label: 'DuckLake',
			tag: 'Catalog in Postgres, snapshots',
			logos: ['ducklake'],
			hot: 'DuckLake: catalog in Postgres (Neon, us-east-2), data as parquet in S3',
			compute: 'DuckDB (dbt-duckdb)',
			keeps: 'Every table, as parquet in S3',
			readers: 'Any DuckDB with the catalog',
			history: 'Snapshots and time travel',
			runs: 'A Postgres catalog',
			why: 'What the lab runs today. Tables persist between runs, with snapshots and time travel, and anyone with the catalog can query them.',
			access: 'The catalog’s Postgres login and the bucket’s keys, both all or nothing: no grants per table',
			format: 'Parquet files and a catalog in plain SQL tables, an open specification; DuckDB is its only engine so far',
			setup: 'A Postgres database (Neon here) and a secret for it; the target attaches the lake'
		},
		{
			label: 'DuckLake + Iceberg',
			tag: 'DuckLake, readable as Iceberg',
			logos: ['ducklake', 'iceberg'],
			hot: 'DuckLake, and Iceberg metadata for every table, listing DuckLake’s own files',
			compute: 'DuckDB, then PyIceberg for the metadata',
			keeps: 'Every table, as parquet in S3',
			readers: 'Any DuckDB with the catalog, and any Iceberg engine: Spark, Trino, Snowflake, PyIceberg',
			history: 'DuckLake’s snapshots, and Iceberg’s own',
			runs: 'A Postgres database, holding both catalogs',
			why: 'DuckLake stays the writer; Iceberg readers read the same files. Nothing is copied: only Iceberg’s metadata is written.',
			access: 'As DuckLake, plus the Iceberg catalog’s login; every Iceberg reader needs the bucket’s keys too',
			format: 'The same parquet, readable as Iceberg, the format most engines read: the least locked in',
			setup: 'PyIceberg, an Iceberg catalog in the same Postgres, inlining turned off, a check of column ids and row counts'
		},
		{
			label: 'Snowflake',
			tag: 'Managed warehouse',
			logos: ['snowflake'],
			hot: 'Snowflake tables (its own storage, on AWS)',
			compute: 'An XSMALL Snowflake warehouse on AWS us-east-1 (dbt-snowflake)',
			keeps: 'Every table, in Snowflake’s storage',
			readers: 'Anyone with a Snowflake role',
			history: 'Time Travel: 1 day on Standard, up to 90 on Enterprise',
			runs: 'Nothing to run; billed per second of warehouse and per TB stored',
			why: 'The managed warehouse, in the region of the buckets. It cannot use the Hugging Face S3 endpoint, so the raw files go in and the marts come out through its internal stages, and that copying counts in its time.',
			access: 'Roles and grants on every database, schema, table and column; a service user with a key pair',
			format: 'Snowflake’s own storage: data leaves only by query or unload (it can also write Iceberg, but not to these buckets)',
			setup: 'An account, a role, a warehouse, a database, a service user with a key pair, and internal stages for the buckets it refuses'
		}
	];

	/** The steps of the pipeline, in order, as steps.json names them. */
	const STEPS = [
		{
			name: 'Load raw into Snowflake',
			what: 'Snowflake only: the six raw files copied from the bucket into its internal stage (it cannot read the Hugging Face S3 endpoint), then loaded into tables with COPY INTO.'
		},
		{
			name: 'Read raw, staging',
			what: 'The six raw parquet files read from S3, typed and renamed: one staging table each.'
		},
		{ name: 'Wide table', what: 'Every order line joined to its order, customer, nation and region: 6 million rows.' },
		{ name: 'Marts', what: 'Four aggregates of the wide table: pricing, revenue by nation and month, customers, suppliers.' },
		{ name: 'Tests', what: '23 tests: unique and non-null keys, relationships, accepted values, and revenue reconciling across the marts.' },
		{ name: 'Export to curated', what: 'The four marts written to the curated bucket as parquet (on Snowflake, unloaded to its stage, then copied to the bucket).' },
		{ name: 'Publish as Iceberg', what: 'Iceberg metadata for every table, pointing at DuckLake’s files.' },
		{ name: 'Publish catalog file', what: 'DuckDB only (not In Memory): its DuckDB file of views uploaded over the catalog readers attach, one PUT, the run’s commit.' }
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
		's3://data-lab-raw/data-platforms/_tpch/sf<scale>/<table>.parquet   (raw, the same files for every platform)',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/mart/<mart>.parquet',
		's3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/runs/<run>.json',
		's3://data-lab-curated/data-platforms/ducklake_iceberg/tpch/sf<scale>/iceberg/   (Iceberg metadata)',
		's3://data-lab-curated/data-platforms/duckdb_lake/tpch/sf<scale>/lake/<model>/   (DuckDB: every table, by month where split)',
		's3://data-lab-curated/data-platforms/duckdb_lake/tpch/sf<scale>/catalog/latest.duckdb   (DuckDB: the catalog readers attach)'
	].join('\n');

	/** The read queries, as TPC-H numbers them. */
	const QUERIES = [
		{ key: 'q1_pricing_summary', label: 'Q1, pricing summary', what: 'one scan of the order lines, grouped' },
		{ key: 'q3_shipping_priority', label: 'Q3, shipping priority', what: 'three tables joined, top 10' },
		{ key: 'q5_local_supplier_volume', label: 'Q5, local supplier volume', what: 'six tables joined' },
		{ key: 'q6_forecast_revenue_change', label: 'Q6, revenue change', what: 'one filtered scan' }
	];
	/** The platforms that keep tables to read. */
	const READERS = ['DuckDB', 'DuckLake', 'DuckLake + Iceberg', 'Snowflake'];
	/** A full run against one changed mart, at BIG, as a chart's table. */
	const rerunChart = $derived({
		columns: ['platform', 'Full run', 'One mart changed'],
		rows: PLATFORMS.map((p) => [p.label, at(scaleRows, p.label, BIG).seconds ?? null, at(kept, p.label, BIG).rerun_seconds ?? null])
	});

	/** The qualitative rows: what it takes to control, leave and set up each platform. @type {{key: 'access' | 'format' | 'setup', label: string}[]} */
	const BEYOND = [
		{ key: 'access', label: 'Access control' },
		{ key: 'format', label: 'Formats and lock-in' },
		{ key: 'setup', label: 'What it took to set up' }
	];
</script>

<PageTitle />

<p class="lede">
	A data platform is three things: cold storage for the files that come in and go out, hot storage for the tables in between, and
	compute to turn one into the other. This article runs one pipeline, from raw files to curated parquet, on {f.platforms} platforms, and
	weighs two things for each: how fast it gets there, and what its extra layer adds on the way. At scale factor 1 the platforms
	take from {s(Math.min(...times))} to {s(Math.max(...times))}; at ten times the data, from {s(Math.min(...scaleRows.filter((r) => r.scale === BIG && r.seconds != null).map((r) => r.seconds)))}
	to {s(Math.max(...scaleRows.filter((r) => r.scale === BIG && r.seconds != null).map((r) => r.seconds)))}. Every one of them gives the same answer.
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
	<strong>TPC-H at scale factors 1 and 10 on {f.platforms} platforms, last run on {f.last_run}.</strong>
	At least three runs per platform at each scale (six of ClickHouse In Memory, and of Snowflake at sf1), each in a fresh container on the same hardware: {f.cpus} CPUs and
	{f.memory_gb} GB ({f.cpu_model}), in the cloud region of the buckets (Snowflake’s compute is its own warehouse, in the same
	region). Besides the time: whether the answers agree, what each platform keeps, how fast its kept tables answer queries, a re-run, and the cost.
</aside>

<div class="kpis">
	{#each PLATFORMS as p (p.label)}
		<div class="kpi" class:pending={total[p.label] == null}>
			<p class="kpi-title">
				{#each p.logos as key (key)}<Logo {key} size={18} />{/each}
				{p.label}
			</p>
			<p class="kpi-tag">{p.tag}</p>
			<p class="kpi-value">{total[p.label] == null ? 'Not run yet' : s(total[p.label])}</p>
		</div>
	{/each}
</div>

<h2>Where the time goes</h2>
<p>
	The pipeline is the same five steps on every platform, with one more on the platform that publishes Iceberg, one on DuckDB, which uploads its catalog file, and one on Snowflake, which has to load the raw files first. Each step adds its own share: the median over a platform’s runs at scale factor 1, in seconds summed over its models or tests. dbt runs four at a time, so a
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
	Reading the raw files and building the staging tables is most of the work on DuckDB In Memory ({s(f.duckdb_staging)}) and ClickHouse In Memory
	({s(f.clickhouse_staging)}, which copies each file into its own tables first). On DuckLake it takes {s(f.ducklake_staging)},
	because each staging table is also written back to S3 and recorded in the catalog, and persisting is what separates the platforms
	from there on: on DuckDB In Memory, the marts and tests take seconds ({s(f.duckdb_models)} for every model, {s(f.duckdb_tests)} for every test); on
	DuckLake every model is an upload ({s(f.ducklake_models)}) and every test a download ({s(f.ducklake_tests)}).
	DuckDB persists every table too, but writes plain parquet and no catalog entries: staging takes {s(f.duckdb_lake_staging)}, every model {s(f.duckdb_lake_models)} and every test {s(f.duckdb_lake_tests)}, and its one extra step, uploading the catalog
	file, {s(f.duckdb_lake_catalog)}.
	{#if f.iceberg_publish != null}
		Publishing as Iceberg adds one more step, {s(f.iceberg_publish)}, for metadata alone: it copies no data, but every table
		is a commit to a catalog.
	{/if}
</p>
<div class="panel">
	<Chart
		name="data-platforms-steps"
		data={data.steps}
		label="Seconds per step of the pipeline, raw to curated, TPC-H sf1, by platform (median over the runs, summed over models or tests)"
		height={260}
		option={barChart(data.steps, { xName: 'Seconds per step (median over the runs, summed over dbt’s nodes)', fmt: 'num0', unit: ' s' })}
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
		option={barChart(data.dbt_time, { xName: 'Seconds, raw to curated (median over the runs)', fmt: 'num0', unit: ' s' })}
	/>
</div>

<h2>At scale</h2>
<p>
	The same pipeline at ten times the data: TPC-H’s scale factor 10, about 60 million order lines, at least three runs per platform on the
	same machine. The ratio is the time against the platform’s own at sf1: ten times the data, ideally not ten times the time.
</p>
<div class="table-wrap">
	<table class="nums">
		<thead>
			<tr>
				<th>Platform</th>
				{#each scales as sc (sc)}<th class="num">sf{sc}</th>{/each}
				{#each scales.filter((sc) => sc > 1) as sc (sc)}<th class="num">sf{sc} ÷ sf1</th>{/each}
			</tr>
		</thead>
		<tbody>
			{#each PLATFORMS as p (p.label)}
				<tr>
					<th scope="row"><span class="named">{#each p.logos as key (key)}<Logo {key} size={16} />{/each}{p.label}</span></th>
					{#each scales as sc (sc)}<td class="num">{timeAt(p.label, sc)}</td>{/each}
					{#each scales.filter((sc) => sc > 1) as sc (sc)}
						<td class="num">{at(scaleRows, p.label, sc).times_sf1 == null ? '–' : `${format(at(scaleRows, p.label, sc).times_sf1, 'num1')}×`}</td>
					{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p>
	DuckDB In Memory scales best: ten times the data took {format(at(scaleRows, 'DuckDB In Memory', BIG).times_sf1, 'num1')}× the time,
	because at sf1 most of its {s(at(scaleRows, 'DuckDB In Memory', 1).seconds)} is fixed cost, and its CPUs had room to spare. ClickHouse In Memory took
	{format(at(scaleRows, 'ClickHouse In Memory', BIG).times_sf1, 'num1')}× ({timeAt('ClickHouse In Memory', BIG)}): it copies every raw file into its own
	tables before any model runs, and that copy grows with the data. The platforms that keep their tables grow with the number of
	requests to the bucket, which grows with the data too: DuckLake {format(at(scaleRows, 'DuckLake', BIG).times_sf1, 'num1')}×, to
	{timeAt('DuckLake', BIG)}, and DuckDB {format(at(scaleRows, 'DuckDB', BIG).times_sf1, 'num1')}×, to
	{timeAt('DuckDB', BIG)}, the fastest at sf10 of the platforms that keep their tables in the bucket. Snowflake’s time at sf10 ({timeAt('Snowflake', BIG)}) is mostly loading the data, which the
	Snowflake section below takes apart. At sf100 the benchmark stopped: DuckDB In Memory and ClickHouse In Memory outgrew the container
	(DuckDB In Memory spilled past its 50 GB disk, ClickHouse In Memory cancelled the wide table), and the rest were not run, because the raw files alone took a
	third of the 100 GB the buckets may hold.
</p>

<h2>Same answer everywhere</h2>
<p>
	Fast is worth nothing if the answer differs. Every platform’s four marts were read back from the curated bucket and compared with DuckDB In Memory’s row by row, on their keys: counts and decimal sums must be equal, averages within a millionth.
</p>
<div class="table-wrap">
	<table class="nums">
		<thead>
			<tr>
				<th>Platform</th>
				{#each scales as sc (sc)}<th class="num">sf{sc}</th>{/each}
			</tr>
		</thead>
		<tbody>
			{#each PLATFORMS.filter((p) => p.label !== 'DuckDB In Memory') as p (p.label)}
				<tr>
					<th scope="row"><span class="named">{#each p.logos as key (key)}<Logo {key} size={16} />{/each}{p.label}</span></th>
					{#each scales as sc (sc)}
						{@const row = at(parity, p.label, sc)}
						<td class="num">
							{row.marts == null ? '–' : row.marts_matching === row.marts ? `All ${row.marts} marts, ${format(row.mart_rows, 'num0')} rows` : `${row.marts_matching} of ${row.marts} marts`}
						</td>
					{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p>
	They agree, every row at every scale, but not by default. Two of the differences that had to be closed are in the findings
	below (ClickHouse’s alias shadowing and its truncating casts). A third is left on purpose and is why averages get a tolerance:
	Snowflake keeps an average of decimals to six places, so 15.122625215… there is 15.122625, while the other engines keep a double.
	Rounding both doesn’t settle it either, since a value rounded twice can land either side of a half. A reconciliation that
	compares engines needs a tolerance for averages, and exact equality for everything else.
</p>

<h2>What the extra layers add</h2>
<p>
	Speed is half of it. On DuckDB In Memory and ClickHouse In Memory, nothing survives the run but the curated files, which is all a pipeline that rebuilds from raw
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
						<span class="status">{p.tag}</span>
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

<h2>What each platform keeps</h2>
<p>
	Hot storage that outlives the run takes room: the bytes of every table a platform keeps after a run, staging to marts.
	DuckDB In Memory and ClickHouse In Memory keep nothing here, only the curated parquet in the bucket that every platform writes.
</p>
<div class="table-wrap">
	<table class="nums">
		<thead>
			<tr><th>Platform</th>{#each scales as sc (sc)}<th class="num">sf{sc}</th>{/each}</tr>
		</thead>
		<tbody>
			{#each PLATFORMS as p (p.label)}
				<tr>
					<th scope="row"><span class="named">{#each p.logos as key (key)}<Logo {key} size={16} />{/each}{p.label}</span></th>
					{#each scales as sc (sc)}<td class="num">{gb(at(kept, p.label, sc).kept_gb)}</td>{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p>
	DuckLake keeps {gb(at(kept, 'DuckLake', BIG).kept_gb)} at sf10, more than the raw parquet it starts from, because the wide
	table repeats every order line with its order, customer and nation. DuckDB keeps the same tables in
	{gb(at(kept, 'DuckDB', BIG).kept_gb)}, its catalog file a few hundred kilobytes of it: the same rows, in parquet it writes with zstd compression. Iceberg adds only its metadata on top, about a megabyte at
	sf1. Snowflake keeps the most ({gb(at(kept, 'Snowflake', BIG).kept_gb)}), since it also keeps the raw tables it loads to work
	from. These are the tables as they stand; history comes on top. DuckLake and Iceberg keep every rebuilt table’s old files until
	their snapshots are expired, so each full run adds about its size again until a cleanup runs, and Snowflake keeps a day of Time Travel. DuckDB keeps no history: a run
	replaces its files in place, so it never grows past one copy. Persisting is a storage bill and a cleanup job, as well as a time cost.
</p>

<h2>Querying the kept tables</h2>
<p>
	What consumers read is the curated layer: that is what the processing is for. It is the same on every platform, the four marts as
	parquet in the same bucket, {z.curated_mb_min}–{z.curated_mb_max} MB at sf1, so whoever reads them gets the same answer at the same
	speed, whichever platform wrote them. Reading the curated layer doesn’t separate the platforms, and isn’t timed here.
</p>
<p>
	The kept tables in hot storage are for something else: exploring the wide table before a mart exists, tracing a wrong number back
	to its staging rows, or pointing a tool at the warehouse instead of the curated files. That is what persisting adds, and how
	well each platform does it is the question here. On DuckDB it is what the catalog file is for: attached read only from S3,
	it puts every dbt model, staging to marts, in front of an ad-hoc query or a check, with nothing else to run. Four TPC-H queries on the kept staging tables, each timed on its first run: by a DuckDB reader in the run’s own container (at sf10, for the DuckLake platforms, in a separate container of the same hardware, after the
	run’s own reads were throttled; for DuckDB, with its catalog file attached from S3), and on Snowflake’s warehouse with its result cache off. DuckDB In Memory and
	ClickHouse In Memory keep nothing, so
	there is nothing of theirs to query.
</p>
<div class="table-wrap">
	<table class="nums">
		<thead>
			<tr>
				<th>Query, sf{BIG}</th>
				{#each READERS as p (p)}<th class="num">{p}</th>{/each}
			</tr>
		</thead>
		<tbody>
			{#each QUERIES as q (q.key)}
				<tr>
					<th scope="row">{q.label}<span class="status">{q.what}</span></th>
					{#each READERS as p (p)}<td class="num">{s(readAt(p, BIG, q.key))}</td>{/each}
				</tr>
			{/each}
			<tr>
				<th scope="row">All four</th>
				{#each READERS as p (p)}<td class="num"><strong>{s(at(kept, p, BIG).read_seconds)}</strong></td>{/each}
			</tr>
		</tbody>
	</table>
</div>
<p>
	For this use the warehouse is built: Snowflake answered all four in {s(at(kept, 'Snowflake', BIG).read_seconds)} at sf10, against
	{s(at(kept, 'DuckLake', BIG).read_seconds)} through DuckLake and {s(at(kept, 'DuckLake + Iceberg', BIG).read_seconds)} through
	DuckDB’s Iceberg reader: its storage sits next to its compute, while a DuckDB reader downloads every column it reads from the bucket first. The two DuckLake readers are within a few seconds of each other, so querying the tables as Iceberg costs next to nothing over querying
	them through DuckLake. Through DuckDB’s catalog file the four took {s(at(kept, 'DuckDB', BIG).read_seconds)}, about the same: a reader
	attaches a file rather than a database, and what is left is downloading the columns from the bucket, as through DuckLake. At sf1 the gap is the same shape, smaller: {s(at(kept, 'Snowflake', 1).read_seconds)} against
	{s(at(kept, 'DuckLake', 1).read_seconds)} through DuckLake and {s(at(kept, 'DuckDB', 1).read_seconds)} through DuckDB’s catalog file. It counts in proportion to how often anyone queries the hot layer: for a pipeline whose
	readers only read curated files, not at all.
</p>

<h2>Re-runs</h2>
<p>
	Pipelines mostly re-run with little changed. Here one mart changed, and the clock runs until it is curated again: rebuilt from
	the kept tables where the platform keeps any (the mart and its tests, plus its export, publish or copy), from the raw files where it
	does not (every model the mart depends on).
</p>
<div class="panel">
	<Chart
		name="data-platforms-rerun"
		data={rerunChart}
		label="Seconds until curated again at sf{BIG}: a full run against one changed mart, by platform"
		height={240}
		option={barChart(rerunChart, { grouped: true, xName: `Seconds at sf${BIG} (median over the runs)`, fmt: 'num0', unit: ' s' })}
	/>
</div>
<p>
	This is where persisted tables pay back: one mart took DuckLake {s(at(kept, 'DuckLake', BIG).rerun_seconds)} against
	{s(at(scaleRows, 'DuckLake', BIG).seconds)} for everything, {format(at(kept, 'DuckLake', BIG).rerun_share * 100, 'num0')}% of a
	full run, and Snowflake {s(at(kept, 'Snowflake', BIG).rerun_seconds)}, {format(at(kept, 'Snowflake', BIG).rerun_share * 100, 'num0')}%.
	DuckDB took {s(at(kept, 'DuckDB', BIG).rerun_seconds)}, {format(at(kept, 'DuckDB', BIG).rerun_share * 100, 'num0')}%:
	the most variable time here from run to run: its mart reads the wide table back through a view over its monthly files, many
	requests for a bucket that throttles them. At sf1 it was the quicker of the two ({s(at(kept, 'DuckDB', 1).rerun_seconds)} against {s(at(kept, 'DuckLake', 1).rerun_seconds)}).
	ClickHouse In Memory, keeping nothing, starts from raw and needed {s(at(kept, 'ClickHouse In Memory', BIG).rerun_seconds)}. And still DuckDB In Memory rebuilt the mart from the raw files in {s(at(kept, 'DuckDB In Memory', BIG).rerun_seconds)}, faster than DuckLake read its own
	kept tables back. At this size, recomputing in memory beats reusing from object storage; persisted tables pay back once the
	rebuild from raw is the expensive part, or someone else needs to read the tables in between.
</p>

<h2>Cost</h2>
<p>
	What a run costs, and a month of one run a day: the container’s time while raw becomes curated (a Hugging Face Jobs CPU container
	at $0.03 an hour), Snowflake’s credits on top for its warehouse ($2 a credit, Standard edition), and the kept tables stored for the
	month ($18 a TB in the Hugging Face buckets, $23 in Snowflake). The raw and curated files in the buckets are the same for every
	platform and left out; so is Neon, whose free tier holds DuckLake’s catalog. DuckDB’s catalog is a file in the bucket,
	counted with its tables.
</p>
<div class="table-wrap">
	<table class="nums">
		<thead>
			<tr>
				<th>Platform</th>
				{#each scales as sc (sc)}<th class="num">Per run, sf{sc}</th>{/each}
				{#each scales as sc (sc)}<th class="num">Per month, sf{sc}</th>{/each}
			</tr>
		</thead>
		<tbody>
			{#each PLATFORMS as p (p.label)}
				<tr>
					<th scope="row"><span class="named">{#each p.logos as key (key)}<Logo {key} size={16} />{/each}{p.label}</span></th>
					{#each scales as sc (sc)}<td class="num">{usd(at(kept, p.label, sc).usd_per_run)}</td>{/each}
					{#each scales as sc (sc)}<td class="num">{usd(at(kept, p.label, sc).usd_per_month)}</td>{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p>
	On a $0.03-an-hour container, every self-run platform costs a fraction of a cent per run and cents a month, even DuckLake taking
	minutes at sf10: at this price the time is the cost that matters, not the money. Snowflake is the other order of magnitude:
	{usd(at(kept, 'Snowflake', BIG).usd_per_run)} a run at sf10 and {usd(at(kept, 'Snowflake', BIG).usd_per_month)} a month, nearly all of
	it credits, because its warehouse bills from the first query to a minute after the last (its auto-suspend), and the minute
	counts even for a second’s work. Small in dollars, large in ratio, and it is the only price here that grows with every
	reader too: each query someone runs on the kept tables is warehouse time.
</p>

<h2>Snowflake, loaded, and its warehouse sizes</h2>
<p>
	Snowflake can’t read the Hugging Face buckets, so its raw files go through its own internal stage. The first runs queried the
	staged files directly, one variant per row cast in every staging model; Snowflake is meant to be loaded, so every run since
	loads them first with <code>COPY INTO</code> tables typed from the files’ own schema, and that is the Snowflake measured above.
	At sf10 it also ran on the next two warehouse sizes, each twice the compute and twice the credits an hour of the last.
</p>
<DataTable
	name="data-platforms-snowflake"
	table={data.snowflake}
	rows={Infinity}
	columns={[
		{ key: 'load_method', label: 'Raw data' },
		{ key: 'warehouse', label: 'Warehouse' },
		{ key: 'scale', label: 'Scale' },
		{ key: 'runs', label: 'Runs' },
		{ key: 'seconds', label: 'Raw to curated (s)', fmt: 'num1' },
		{ key: 'load_seconds', label: 'Load (s)', fmt: 'num1' },
		{ key: 'put_seconds', label: 'into the stage (s)', fmt: 'num1' },
		{ key: 'copy_seconds', label: 'COPY INTO (s)', fmt: 'num1' },
		{ key: 'dbt_seconds', label: 'dbt (s)', fmt: 'num1' },
		{ key: 'credits', label: 'Credits', fmt: 'num3' },
		{ key: 'usd_per_run', label: 'Per run ($)', fmt: 'num2' }
	]}
/>
<p>
	Loading moves the work, and here adds to it: at sf1, querying the stage spent {s(sfAt('Query the stage', 'XSMALL', 1).dbt_seconds)} in
	dbt; loading first spends {s(sfAt('COPY INTO tables', 'XSMALL', 1).load_seconds)} loading and {s(sfAt('COPY INTO tables', 'XSMALL', 1).dbt_seconds)}
	in dbt. At sf10 the load is {s(sfAt('COPY INTO tables', 'XSMALL', BIG).load_seconds)} of {s(sfAt('COPY INTO tables', 'XSMALL', BIG).seconds)}.
	The detour through the container, downloading each file from the bucket and putting it in the stage, is only
	{s(sfAt('COPY INTO tables', 'XSMALL', BIG).put_seconds)} of it; the rest, {s(sfAt('COPY INTO tables', 'XSMALL', BIG).copy_seconds)}, is
	Snowflake’s own <code>COPY INTO</code>, and it is the same on every warehouse size. Snowflake loads each file on one thread, and
	each table here is one file, the order lines 1.5 GB of it at sf10: a bigger warehouse has more threads and nothing to give them.
	Snowflake’s advice is files of about 100 to 250 MB; split that way, the load would scale with the warehouse. The part the
	warehouse does run in parallel, dbt, went from {s(sfAt('COPY INTO tables', 'XSMALL', BIG).dbt_seconds)} on XSMALL to
	{s(sfAt('COPY INTO tables', 'SMALL', BIG).dbt_seconds)} on SMALL and {s(sfAt('COPY INTO tables', 'MEDIUM', BIG).dbt_seconds)} on
	MEDIUM, while the credits per run doubled with each size
	({format(sfAt('COPY INTO tables', 'XSMALL', BIG).credits, 'num3')}, {format(sfAt('COPY INTO tables', 'SMALL', BIG).credits, 'num3')},
	{format(sfAt('COPY INTO tables', 'MEDIUM', BIG).credits, 'num3')}). For this pipeline the smallest warehouse is the right one: the
	way to make Snowflake faster is to load it in many files, not to pay for a bigger warehouse.
</p>

<h2>DuckLake’s catalog</h2>
<p>
	DuckLake’s catalog is a Postgres database, here on Neon in AWS us-east-2, one region away from the buckets and the compute in
	us-east-1. Every table a run writes is a few round trips to it. To see what the distance costs, the same DuckLake ran with its
	catalog in a DuckDB file in the run’s own container, its data in S3 as usual: not a setup anyone would run, since the catalog goes
	with the container, but the closest a catalog gets.
</p>
<div class="table-wrap">
	<table class="nums">
		<thead>
			<tr><th>Catalog</th>{#each scales.filter((sc) => sc <= BIG) as sc (sc)}<th class="num">Full run, sf{sc}</th><th class="num">One mart, sf{sc}</th>{/each}</tr>
		</thead>
		<tbody>
			{#each [['DuckLake', 'Postgres, a region away'], ['DuckLake, local catalog', 'DuckDB file, in the container']] as [label, where] (label)}
				<tr>
					<th scope="row">{where}</th>
					{#each scales.filter((sc) => sc <= BIG) as sc (sc)}
						<td class="num">{s(at(catalog, label, sc).seconds)}</td>
						<td class="num">{s(at(catalog, label, sc).rerun_seconds)}</td>
					{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p>
	At sf1 the distance is a large share: {s(at(catalog, 'DuckLake', 1).seconds)} against {s(at(catalog, 'DuckLake, local catalog', 1).seconds)},
	and a changed mart {s(at(catalog, 'DuckLake', 1).rerun_seconds)} against {s(at(catalog, 'DuckLake, local catalog', 1).rerun_seconds)}. At
	sf10 the full run’s gap grows in seconds and shrinks in share ({s(at(catalog, 'DuckLake', BIG).seconds)} against
	{s(at(catalog, 'DuckLake, local catalog', BIG).seconds)}), within the run-to-run spread the bucket’s throttling causes, and a changed
	mart takes the same time either way. The catalog costs per table and per commit, the bucket per byte: a catalog in the buckets’
	region would take about a third off DuckLake’s small runs, and a small share off its large ones, where the time is the bucket’s.
</p>

<h2>Access, formats and setup</h2>
<p>
	Three things the stopwatch doesn’t see. Who can read the tables, and how finely that can be set. Whether the data can leave, in a
	format another engine reads. And what it took, here, to get the pipeline running at all.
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
						<span class="status">{p.tag}</span>
					</th>
				{/each}
			</tr>
		</thead>
		<tbody>
			{#each BEYOND as row (row.key)}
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
<p>
	Access is where the managed warehouse is furthest ahead: in Snowflake a grant can stop at a column, while every other platform here
	is as open as its bucket keys and its catalog login. Formats run the other way: the files DuckDB, DuckLake and Iceberg leave behind
	are parquet that any engine reads, and with Iceberg’s metadata on top, most engines can read them as tables; Snowflake’s tables
	are Snowflake’s until they are unloaded. DuckDB’s parquet is the plainest of all, folders of files any engine reads, while its catalog is a DuckDB file only the
	DuckDB engine opens. Setup tracks what a platform adds: nothing for DuckDB In Memory, a server for ClickHouse In Memory, a materialization and an upload for DuckDB, a database for DuckLake, a second catalog for Iceberg, and for Snowflake an account’s worth of objects, plus a detour through its own stages.
</p>

<h2>Findings</h2>
<ol class="findings">
	<li>
		<strong>DuckDB In Memory is fastest at every size it fits, and the cheapest to re-run.</strong> DuckDB In Memory read the raw files once, built
		and tested everything in RAM and wrote the curated parquet in {s(f.duckdb)} at sf1 and {timeAt('DuckDB In Memory', BIG)} at sf10, and it
		rebuilt a changed mart from raw faster than any platform rebuilt it from kept tables. Its limit is the machine: at sf100 it spilled past
		the container’s 50 GB disk and was stopped. And what it adds is nothing: no table to query afterwards, no history.
	</li>
	<li>
		<strong>Persisted tables cost a multiple of the time, and pay back in what they enable, not in speed.</strong> DuckLake took
		{f.ducklake_vs_duckdb}× DuckDB In Memory’s time at sf1 and {format(at(scaleRows, 'DuckLake', BIG).seconds / at(scaleRows, 'DuckDB In Memory', BIG).seconds, 'num0')}×
		at sf10: every table is written to S3 and recorded in the catalog, and every test reads it back. A changed mart then takes a
		fraction of a full run ({format(at(kept, 'DuckLake', BIG).rerun_share * 100, 'num0')}% at sf10), and the tables are there for
		anyone with the catalog, with snapshots to go back to. That is what the time buys; at these sizes it does not buy speed.
	</li>
	<li>
		<strong>DuckDB keeps every table for less than DuckLake’s time, by giving up history.</strong> Every dbt model written
		to S3 as parquet, with a DuckDB file of views over them as the catalog, also in S3: {s(f.duckdb_lake)} at sf1
		({f.duckdb_lake_vs_duckdb}× DuckDB In Memory) and {timeAt('DuckDB', BIG)} at sf10, against DuckLake’s
		{s(f.ducklake)} and {timeAt('DuckLake', BIG)}, in {gb(at(kept, 'DuckDB', BIG).kept_gb)} rather than
		{gb(at(kept, 'DuckLake', BIG).kept_gb)}. The catalog is a {s(f.duckdb_lake_catalog)} upload and the run’s commit, and anyone
		with the bucket’s keys attaches it to check any model ad hoc. What it gives up: snapshots and time travel (a run replaces
		the files in place), a catalog only the DuckDB engine reads, and more than one writer at a time. For one pipeline and many readers, the
		simplest lake here that keeps its tables.
	</li>
	<li>
		<strong>Iceberg readers cost per table, not per row.</strong> Publishing every DuckLake table as Iceberg took
		{s(f.iceberg_publish)} for {f.iceberg_tables} tables at sf1 and {s(at(objects(data.results), 'DuckLake + Iceberg', BIG).publish_seconds)}
		at sf10, ten times the data: no data is copied, since DuckLake’s parquet files carry the column ids Iceberg expects, and only
		metadata is written. Querying the kept tables through Iceberg was within a few seconds of querying them through DuckLake. For a fixed
		price per table, Spark, Trino, Snowflake or PyIceberg can read the same tables without DuckDB.
	</li>
	<li>
		<strong>ClickHouse In Memory keeps pace at sf1 and falls behind with the data.</strong> {s(f.clickhouse)} at sf1, {f.clickhouse_vs_duckdb}× DuckDB In Memory’s, then {timeAt('ClickHouse In Memory', BIG)} at sf10, {format(at(scaleRows, 'ClickHouse In Memory', BIG).seconds / at(scaleRows, 'DuckDB In Memory', BIG).seconds, 'num1')}×:
		it copies every raw file into its own tables first, with busier CPUs (peak {f.clickhouse_cpu}% against {f.duckdb_cpu}%) and more
		memory ({f.clickhouse_mem} GB). Run like this, a server per run, it adds nothing over DuckDB In Memory; a deployed one would keep its tables
		and its users, at the cost of running it.
	</li>
	<li>
		<strong>Snowflake is the slowest to load and the most expensive, and adds the most.</strong> Loading is most of its
		{timeAt('Snowflake', BIG)} at sf10: <code>COPY INTO</code> loads each file on one thread, and each table here is one large file,
		so no warehouse size shortens it; loaded in files of a few hundred megabytes, it would scale with the warehouse. At
		{usd(at(kept, 'Snowflake', BIG).usd_per_run)} a run it costs over a hundred times any self-run platform, still cents. Once loaded,
		it re-ran a changed mart in {s(at(kept, 'Snowflake', BIG).rerun_seconds)}, and its kept tables answer queries in seconds where a DuckDB reader pulls them from the bucket first, which matters to whoever queries the hot layer rather than the curated files. It adds
		the most: managed storage, Time Travel, roles and grants to a column, and nothing to run.
	</li>
	<li>
		<strong>Every platform gives the same answer, once the SQL is made to.</strong> All four marts matched DuckDB In Memory’s row for row at
		every scale. Getting there took three fixes. In ClickHouse, a column alias shadows the column it is named after, so
		<code>sum(revenue) as revenue</code> turned a later <code>sum(revenue * (1 + tax))</code> into an aggregate of an aggregate;
		the fix is the rule that applies anyway, never naming an aggregate after its column (<code>sum_revenue</code>). ClickHouse’s cast to
		decimal truncates where the DuckDB engine’s rounds, so every total is rounded before its cast. And Snowflake’s averages are decimals to
		six places, so averages are compared with a tolerance. One dbt project ran everywhere, with a macro per adapter for what differs
		(reading and writing S3) and these fixes.
	</li>
	<li>
		<strong>Object storage is the shared bottleneck, and a noisy one.</strong> Every platform that keeps its tables in the bucket
		makes many small requests, and the Hugging Face buckets throttle bursts of them (HTTP 503, SlowDown). It made the DuckLake
		platforms’ times at sf10 vary by more than a minute from run to run ({s(at(objects(data.results), 'DuckLake', BIG).seconds_min)}
		to {s(at(objects(data.results), 'DuckLake', BIG).seconds_max)}), where DuckDB In Memory’s varied by about a second. A lake on object storage
		inherits the storage’s request limits; a lake on the cloud provider’s own S3 would have higher ones.
	</li>
</ol>

<h2>Caveats</h2>
<ul class="list">
	<li>
		<strong>An XSMALL warehouse is not the container’s {f.cpus} CPUs.</strong> Snowflake’s compute is its own: an XSMALL is one node
		of undisclosed size. The comparison is between what each platform offers at its smallest, not per CPU; the warehouse sizes show
		how Snowflake’s part scales.
	</li>
	<li>
		<strong>Snowflake is measured through a detour, with files not sized for it.</strong> It refuses the Hugging Face S3 endpoint,
		so its raw files go in and its marts come out through internal stages, and that copying counts in its time (it is the smaller
		part). The raw files are one per table, which every other platform reads well and Snowflake’s <code>COPY INTO</code> loads on one
		thread each. Its first runs queried the staged files; the runs compared load them with <code>COPY INTO</code>; both are shown above.
	</li>
	<li>
		<strong>DuckDB adds two columns.</strong> Its order lines, orders and wide table are split by month, so they carry
		<code>ship_month</code> or <code>order_month</code>, which the other platforms’ tables don’t; the marts are the same everywhere.
	</li>
	<li>
		<strong>DuckLake’s catalog is a region away.</strong> Postgres on Neon in us-east-2, the data in us-east-1: the local-catalog
		runs show what that costs, a large share at sf1, a small one at sf10.
	</li>
	<li>
		<strong>Startup is left out.</strong> The time is from the first raw read to the last curated file: the container’s start, the
		Python environment, ClickHouse’s server start and the orchestrator are outside it. Snowflake’s warehouse resuming from suspend
		happens at its first query, so it is inside.
	</li>
	<li>
		<strong>The buckets throttle.</strong> Runs went one at a time, and the DuckDB engine waits throttled requests out (up to eight retries,
		from a second) rather than failing; a throttled run’s waits are in its time. The read queries at sf10 on the DuckLake platforms
		and DuckDB were measured in a run of their own, on four threads, after the runs’ own were throttled. One of DuckDB’s sf1 runs overlapped its sf10 runs and was throttled to {s(at(objects(data.results), 'DuckDB', 1).seconds_max)}; the medians
		leave it out.
	</li>
	<li>
		<strong>Two scales, small samples.</strong> Three to six runs per platform at sf1 and sf10, medians shown. sf100 was attempted and
		stopped: DuckDB In Memory and ClickHouse In Memory outgrew the container’s memory and 50 GB disk, and the raw files alone filled a third of the
		buckets’ 100 GB quota, so the platforms that persist were not run at it. The data is TPC-H’s and one of its queries shapes a
		mart, but this is not a TPC-H benchmark result.
	</li>
	<li>
		<strong>Prices are list prices, December 2026.</strong> Hugging Face Jobs’ CPU container at $0.03 an hour, Snowflake Standard
		edition at $2 a credit and $23 a TB a month, Hugging Face storage at $18 a TB a month; Snowflake’s credits are estimated from its
		query history (first query to last, plus its 60-second auto-suspend).
	</li>
</ul>

<h2>All results</h2>
<p>
	Medians over the runs. Raw to curated is dbt’s time, plus the Iceberg publish, DuckDB’s catalog upload and Snowflake’s stage copies where there are any. Model and test seconds are summed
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
		{ key: 'catalog_seconds', label: 'Catalog file (s)', fmt: 'num2' },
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
						<span class="status">{p.tag}</span>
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
	DuckDB at a chosen scale factor, so the same run can be repeated at ten times the size. It uses TPC-H’s data and one of
	its queries, and is not a TPC-H benchmark result. A run counts only if every test passes; the curated files are then written, and
	the run’s record (the machine, and the time of every model and test) is saved next to them. Each platform works in its own folders
	of the curated bucket, and all of them read one shared set of raw files:
</p>
<pre><code>{LAYOUT}</code></pre>
<p>
	In dbt, each platform is a target in <code>profiles.yml</code>. The models don’t change between targets; where the SQL dialects
	differ, for example reading a raw file from S3 or writing the curated parquet, a macro is dispatched per adapter. DuckLake + Iceberg
	is DuckLake’s target with its own schema, followed by one more step: PyIceberg writes an Iceberg table for each DuckLake table,
	listing DuckLake’s files, in an Iceberg catalog kept in the same Postgres database, and checks its row count against DuckLake’s.
	One setting differs from DuckLake’s: DuckLake keeps a small table’s rows in its catalog rather than in a file, which Iceberg
	cannot list, so that schema writes every table to a file. DuckDB is a target of its own (duckdb_lake), a DuckDB file rather than memory,
	with one materialization in place of dbt’s table: each model is written to S3 as parquet with DuckDB’s <code>COPY</code>
	(dbt-duckdb’s external location, split by month where a model has a date to split on, and a new file every 512 MB, DuckLake’s default file size), and a view over the files is created in the
	file. After a passing run the file, views only, is uploaded as the catalog, and readers attach it read only from S3. In
	Dagster, the benchmark is one job, and each platform is a partition of its assets: raw files, the dbt build, the curated files.
</p>
<p>
	Every run is a fresh Hugging Face Jobs container with the same hardware, in the AWS region of the buckets, so the platforms differ
	and the machine does not. ClickHouse In Memory runs ClickHouse as a server inside the same container. The time that counts is from the first raw read
	to the last curated file, without the orchestrator around it. The container records its limits before the run and, every second,
	what the run uses of them. Snowflake does its work on an XSMALL warehouse in the same region, so for it the container’s use is only
	dbt’s; its copies between the buckets and its internal stages count in its time, on the same terms as every other platform’s
	reading and writing of the buckets.
</p>
<p>
	After a run’s tests pass, and outside its time, the same container measures the rest: the bytes of the tables the platform keeps
	(DuckLake’s file list, Iceberg’s metadata files, DuckDB’s parquet and catalog file, Snowflake’s table sizes), the four read queries on them, a re-run with one mart
	changed (dbt’s <code>--select</code> of that mart, or of everything it depends on where nothing is kept), and for Snowflake the
	credits its warehouse used. The raw files are generated once per scale by DuckDB’s TPC-H extension into one shared folder, which
	every platform reads, so every platform reads the same bytes. The marts of every
	platform’s latest run are compared with DuckDB In Memory’s for the parity table.
</p>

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
	.kpi-tag {
		margin: 0.1rem 0 0.35rem;
		font-size: 0.78rem;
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
	.steps,
	.nums {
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
