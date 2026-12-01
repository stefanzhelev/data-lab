// Keeps the source query results in git, so CI builds the site from the same data you see locally
// and never calls the source APIs (Eurostat takes ~5 min).
//
//   node scripts/data.mjs save     after `evidence sources` (npm's postsources hook)
//   node scripts/data.mjs restore  before `evidence build` (npm's prebuild hook)
//
// Evidence writes the results to .evidence/template/static/data (not tracked) and lists the current
// ones in its manifest.json; it never deletes results of removed queries. `save` copies the manifest
// and only the files it lists into source-data/ (tracked), so stale results don't get committed.
// `restore` puts them back where the build reads them.

import fs from 'node:fs';
import path from 'node:path';

const LIVE = '.evidence/template/static/data';
const SAVED = 'source-data';

function copyData(from, to) {
	const manifestPath = path.join(from, 'manifest.json');
	if (!fs.existsSync(manifestPath)) {
		console.error(`${manifestPath} not found: run \`npm run sources\` first`);
		process.exit(1);
	}
	const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
	fs.rmSync(to, { recursive: true, force: true });
	let count = 0;
	for (const files of Object.values(manifest.renderedFiles ?? {})) {
		for (const file of files) {
			// manifest paths start with static/data/; copy the query's folder (results + .schema.json)
			const dir = path.dirname(path.relative('static/data', file));
			fs.cpSync(path.join(from, dir), path.join(to, dir), { recursive: true });
			count++;
		}
	}
	fs.copyFileSync(manifestPath, path.join(to, 'manifest.json'));
	console.log(`copied manifest.json and ${count} query results from ${from} to ${to}`);
}

const command = process.argv[2];
if (command === 'save') copyData(LIVE, SAVED);
else if (command === 'restore') copyData(SAVED, LIVE);
else {
	console.error('usage: node scripts/data.mjs save|restore');
	process.exit(1);
}
