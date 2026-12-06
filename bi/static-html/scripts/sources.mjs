// `npm run sources [-- [--cached] <source>...]`: runs the SQL in sources/ with DuckDB and writes the
// results as JSON to .data/ (not in git). scripts/publish_data.py then copies a source's folder to the
// R2 bucket behind data.stefanzhelev.com (lab-data/<source>/), where the pages read it
// (src/lib/data.js), so `npm run dev` and `npm run build` never need DuckDB or the source data.
// The Dagster pipelines run both, as the last step of each source (dagster/data_lab_dagster/pipeline.py).
//
// For each source, in a fresh in-memory database:
//
//   sources/<source>/setup.sql           0. optional, runs first: credentials (CREATE SECRET), settings.
//                                           ${VAR} in it is replaced by the environment variable VAR,
//                                           read from the environment or the repo's .env; nothing
//                                           else is substituted, and it is never cached or exported
//   sources/<source>/tables/<name>.sql   1. raw tables, loaded in parallel as table <name> and not
//                                           exported (like Evidence's source queries)
//   sources/<source>/connection.sql      2. runs next: load files, define shared tables and views
//   sources/<source>/**/<query>.sql      3. one result each -> .data/<source>/**/<query>.json
//
// Paths inside the SQL are relative to bi/static-html/ (e.g. '../../data/input/owid_energy.csv').
//
// The raw tables are also saved to .cache/<source>.duckdb (not in git). With --cached they are read
// from there instead of from their sources, for working on the queries without waiting for slow APIs
// (Eurostat takes minutes).
//
// Every result is a table, {"columns": [...], "rows": [[...], ...]}: the column names once, not on
// every row, and only what the dashboard draws, rounded in the SQL. ECharts reads it as a dataset
// as is (dimensions = columns, source = rows); src/lib/data.js turns it into objects where needed.
//
// No SQL runs in the browser, so interactivity is precomputed here. A query that starts with
//
//   -- split: <column>[, <column>...]
//
// is written once per combination of values of those columns (without them), to
// <query>/<slug>.json, plus <query>/index.json listing the values and their files
// ({"columns": [<column>..., "file"], ...}): a dropdown's options come from the index and picking a
// value fetches just that file (useSplit in src/lib/split.svelte.js).

import fs from 'node:fs';
import path from 'node:path';
import { DuckDBInstance } from '@duckdb/node-api';

const SOURCES = 'sources';
const OUT = '.data'; // published to R2 by scripts/publish_data.py
const CACHE = '.cache';
const PARALLEL = 8; // raw tables loaded at once
const ENV_FILE = '../../.env'; // the repo's .env, for ${VAR} in setup.sql

if (fs.existsSync(ENV_FILE)) process.loadEnvFile(ENV_FILE); // doesn't override variables already set

/** Lower-case ASCII file name for a value, e.g. "Côte d'Ivoire" -> "cote-d-ivoire". */
const slug = (value) =>
	String(value)
		.normalize('NFKD')
		.replace(/[̀-ͯ]/g, '')
		.toLowerCase()
		.replace(/[^a-z0-9]+/g, '-')
		.replace(/^-|-$/g, '') || 'empty';

/** A DuckDB value as plain JSON: BIGINTs as numbers, dates and timestamps as ISO strings. */
function plain(value) {
	if (typeof value === 'bigint') return Number(value);
	if (value instanceof Date) return value.toISOString();
	if (value && typeof value === 'object') return String(value); // DATE, DECIMAL, INTERVAL... wrappers
	return value;
}

/** All .sql files under dir except setup.sql, connection.sql and tables/, as paths relative to dir. */
function queries(dir, rel = '') {
	return fs.readdirSync(path.join(dir, rel), { withFileTypes: true }).flatMap((entry) => {
		const file = path.join(rel, entry.name);
		if (entry.isDirectory()) return file === 'tables' ? [] : queries(dir, file);
		return entry.name.endsWith('.sql') && file !== 'connection.sql' && file !== 'setup.sql' ? [file] : [];
	});
}

function write(file, table) {
	fs.mkdirSync(path.dirname(file), { recursive: true });
	const json = JSON.stringify(table);
	fs.writeFileSync(file, json + '\n');
	return json.length;
}

const kb = (bytes) => `${(bytes / 1024).toFixed(1)} KB`;
const seconds = (started) => `${((performance.now() - started) / 1000).toFixed(1)} s`;
const quote = (name) => `"${name.replaceAll('"', '""')}"`;

/** Step 0: sources/<source>/setup.sql with ${VAR} filled in from the environment (SQL-quoted). */
async function runSetup(con, source) {
	const file = path.join(SOURCES, source, 'setup.sql');
	if (!fs.existsSync(file)) return;
	const sql = fs.readFileSync(file, 'utf8').replace(/\$\{(\w+)\}/g, (_, name) => {
		const value = process.env[name];
		if (value == null) throw new Error(`${file}: environment variable ${name} is not set (add it to ${ENV_FILE})`);
		return value.replaceAll("'", "''");
	});
	await con.run(sql);
}

/** Step 1: the raw tables in sources/<source>/tables/, from their sources or from the cache. */
async function loadTables(db, con, source, cached) {
	const dir = path.join(SOURCES, source, 'tables');
	if (!fs.existsSync(dir)) return;
	const names = fs
		.readdirSync(dir)
		.filter((f) => f.endsWith('.sql'))
		.map((f) => f.replace(/\.sql$/, ''))
		.sort();
	const cacheFile = path.join(CACHE, `${source}.duckdb`);
	const started = performance.now();

	if (cached) {
		if (!fs.existsSync(cacheFile)) throw new Error(`${cacheFile} not found: run without --cached first`);
		await con.run(`ATTACH '${cacheFile}' AS cache (READ_ONLY)`);
		for (const name of names) await con.run(`CREATE TABLE ${quote(name)} AS SELECT * FROM cache.${quote(name)}`);
		await con.run('DETACH cache');
		console.log(`  ${names.length} tables from ${cacheFile}  (${seconds(started)})`);
		return;
	}

	const queue = [...names];
	async function worker() {
		const c = await db.connect();
		for (let name = queue.shift(); name; name = queue.shift()) {
			const sql = fs.readFileSync(path.join(dir, `${name}.sql`), 'utf8').trim().replace(/;$/, '');
			const t = performance.now();
			await c.run(`CREATE TABLE ${quote(name)} AS\n${sql}`);
			const n = (await c.runAndReadAll(`SELECT count(*) FROM ${quote(name)}`)).getRows()[0][0];
			console.log(`  table ${name}  ${n} rows  (${seconds(t)})`);
		}
		c.closeSync();
	}
	await Promise.all(Array.from({ length: Math.min(PARALLEL, names.length) }, worker));

	fs.mkdirSync(CACHE, { recursive: true });
	fs.rmSync(cacheFile, { force: true });
	await con.run(`ATTACH '${cacheFile}' AS cache`);
	for (const name of names) await con.run(`CREATE TABLE cache.${quote(name)} AS SELECT * FROM ${quote(name)}`);
	await con.run('DETACH cache');
	console.log(`  ${names.length} tables loaded and cached in ${cacheFile}  (${seconds(started)})`);
}

async function runSource(source, cached) {
	const dir = path.join(SOURCES, source);
	// Only the secrets a source's setup.sql creates, not ones other tools stored in ~/.duckdb.
	const db = await DuckDBInstance.create(':memory:', { allow_persistent_secrets: 'false' });
	const con = await db.connect();

	await runSetup(con, source);
	await loadTables(db, con, source, cached);
	const setup = path.join(dir, 'connection.sql');
	if (fs.existsSync(setup)) await con.run(fs.readFileSync(setup, 'utf8'));

	// Start clean, so results of removed or renamed queries don't linger.
	fs.rmSync(path.join(OUT, source), { recursive: true, force: true });

	let total = 0;
	for (const file of queries(dir).sort()) {
		const sql = fs.readFileSync(path.join(dir, file), 'utf8');
		const started = performance.now();
		let reader;
		try {
			reader = await con.runAndReadAll(sql);
		} catch (e) {
			throw new Error(`${dir}/${file}: ${e.message}`);
		}
		const columns = reader.columnNames();
		const rows = reader.getRowsJS().map((row) => row.map(plain));
		const name = file.replace(/\.sql$/, '');
		const ms = `${Math.round(performance.now() - started)} ms`;

		const split = sql
			.match(/^\s*--\s*split:\s*(.+)$/m)?.[1]
			.split(',')
			.map((s) => s.trim())
			.filter(Boolean);
		if (!split) {
			const size = write(path.join(OUT, source, `${name}.json`), { columns, rows });
			total += size;
			console.log(`  ${source}/${name}.json  ${rows.length} rows, ${kb(size)}  (${ms})`);
			continue;
		}

		const at = split.map((col) => {
			const i = columns.indexOf(col);
			if (i < 0) throw new Error(`${dir}/${file}: split column "${col}" is not in the result`);
			return i;
		});
		const keep = columns.map((_, i) => i).filter((i) => !at.includes(i));
		const groups = new Map();
		for (const row of rows) {
			const values = at.map((i) => row[i]);
			const key = JSON.stringify(values);
			if (!groups.has(key)) groups.set(key, { values, rows: [] });
			groups.get(key).rows.push(keep.map((i) => row[i]));
		}
		const index = [];
		const used = new Set();
		let size = 0;
		for (const { values, rows: groupRows } of groups.values()) {
			const base = values.map(slug).join('--');
			let fileSlug = base;
			for (let n = 2; used.has(fileSlug); n++) fileSlug = `${base}-${n}`;
			used.add(fileSlug);
			index.push([...values, fileSlug]);
			size += write(path.join(OUT, source, name, `${fileSlug}.json`), { columns: keep.map((i) => columns[i]), rows: groupRows });
		}
		index.sort((a, b) => a.join('\u0000').localeCompare(b.join('\u0000')));
		size += write(path.join(OUT, source, name, 'index.json'), { columns: [...split, 'file'], rows: index });
		total += size;
		console.log(`  ${source}/${name}/  ${groups.size} files by ${split.join(', ')}, ${rows.length} rows, ${kb(size)}  (${ms})`);
	}
	console.log(`  ${source}: ${kb(total)} of JSON`);
	con.closeSync();
	db.closeSync();
}

const args = process.argv.slice(2);
const cached = args.includes('--cached');
const picked = args.filter((a) => !a.startsWith('--'));
const all = fs.readdirSync(SOURCES, { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name);
for (const name of picked) {
	if (!all.includes(name)) {
		console.error(`no source "${name}" in ${SOURCES}/ (have: ${all.join(', ')})`);
		process.exit(1);
	}
}
for (const source of picked.length ? picked : all) {
	console.log(`${source}`);
	await runSource(source, cached);
}
