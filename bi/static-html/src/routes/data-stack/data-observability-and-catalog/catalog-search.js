// The dbt catalog's search: a MiniSearch index of catalog.json, built in the browser (some 400 entries
// index in a few milliseconds), and the helpers that show what matched. Search as you type, with
// prefixes (aei_ma finds aei_mart_*) and small typos (findx finds findex), names ranked over columns,
// columns over descriptions, like the Pagefind search of Astro's docs, but over the page's data.
import MiniSearch from 'minisearch';

/** @typedef {{id: string, type: string, name: string, group: string, folder: string, relation: string | null,
 *   description: string, columns: [string, string, string | null][], depends_on: string[], macros: string[],
 *   test: string | null, column: string | null, location: string | null, code: string, in_graph: boolean,
 *   tags: string[]}} Entry */

export const TYPES = [
	{ key: 'source', label: 'Sources' },
	{ key: 'model', label: 'Models' },
	{ key: 'test', label: 'Tests' },
	{ key: 'macro', label: 'Macros' }
];
export const TYPE_LABEL = /** @type {Record<string, string>} */ ({ source: 'source', model: 'model', test: 'test', macro: 'macro' });

/** Words, and the parts of snake_case or dotted names: "aei_mart_x" -> aei_mart_x, aei, mart, x. @param {string} text */
export function tokenize(text) {
	const out = [];
	for (const word of text.split(/[\s,;:()"'`[\]{}=<>|/]+/)) {
		const w = word.replace(/^[.\-*]+|[.\-*]+$/g, '');
		if (!w) continue;
		out.push(w);
		const parts = w.split(/[_.\-]+/).filter(Boolean);
		if (parts.length > 1) out.push(...parts);
	}
	return out;
}

/** @param {Entry} e @param {string} field */
function extractField(e, field) {
	switch (field) {
		case 'columnNames':
			return [...e.columns.map((c) => c[0]), e.column ?? ''].join(' ');
		case 'columnText':
			return e.columns.map((c) => c[1]).join(' ');
		case 'kind':
			return [e.type, e.folder, e.test ?? '', ...e.tags].join(' ');
		default:
			return /** @type {any} */ (e)[field] ?? '';
	}
}

/** The index of every entry. @param {Entry[]} entries */
export function buildIndex(entries) {
	const index = new MiniSearch({
		idField: 'id',
		fields: ['name', 'relation', 'columnNames', 'description', 'columnText', 'kind'],
		extractField: /** @type {any} */ (extractField),
		tokenize,
		searchOptions: {
			boost: { name: 5, relation: 3, columnNames: 2, description: 1, columnText: 0.6, kind: 0.5 },
			prefix: true,
			fuzzy: (term) => (term.length > 4 ? 0.2 : false),
			combineWith: 'AND'
		}
	});
	index.addAll(entries);
	return index;
}

/**
 * Search: the matching entries' ids, best first, and the words of theirs that matched (for highlighting).
 * @param {MiniSearch} index
 * @param {string} query
 * @returns {{id: string, score: number, terms: string[]}[]}
 */
export function search(index, query) {
	const q = query.trim();
	if (!q) return [];
	return index.search(q).map((r) => ({ id: String(r.id), score: r.score, terms: r.terms }));
}

/** @param {string} s */
const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/**
 * A text in parts, the matched words marked: [{text, hit}], for {#each} (no {@html}).
 * @param {string | null | undefined} text
 * @param {string[]} terms
 * @returns {{text: string, hit: boolean}[]}
 */
export function highlight(text, terms) {
	if (!text) return [];
	// at the start of a word or a name's part only, and not single characters (the 3 of iso_alpha_3)
	const words = terms.filter((t) => t.length > 1);
	if (!words.length) return [{ text, hit: false }];
	const re = new RegExp(`(?<![\\p{L}\\p{N}])(${words.sort((a, b) => b.length - a.length).map(escape).join('|')})`, 'giu');
	// split() with a capturing group: the matches are the odd parts
	return text
		.split(re)
		.map((part, i) => ({ text: part, hit: i % 2 === 1 }))
		.filter((p) => p.text);
}

/**
 * A description cut to about `size` characters around its first match (or its start), for a result line.
 * @param {string} text
 * @param {string[]} terms
 * @param {number} size
 */
export function excerpt(text, terms, size = 160) {
	if (!text || text.length <= size) return text ?? '';
	const lower = text.toLowerCase();
	const at = Math.min(...terms.map((t) => lower.indexOf(t.toLowerCase())).filter((i) => i >= 0), Infinity);
	const start = at === Infinity || at < size / 3 ? 0 : Math.max(0, text.lastIndexOf(' ', at - size / 3) + 1);
	const end = Math.min(text.length, start + size);
	return `${start ? '…' : ''}${text.slice(start, end).trim()}${end < text.length ? '…' : ''}`;
}

/**
 * The columns of an entry a search matched, by name or description.
 * @param {Entry} e
 * @param {string[]} terms
 */
export function matchedColumns(e, terms) {
	if (!terms.length) return [];
	const t = terms.map((x) => x.toLowerCase());
	return e.columns.filter((c) => t.some((x) => c[0].toLowerCase().includes(x) || c[1].toLowerCase().includes(x)));
}

/** The groups in the order the catalog lists them: the sources by title, then the benchmark, smoke and shared macros. */
const LAST = ['data_platforms', 'smoke', 'shared'];
/** @param {string[]} groups @param {(g: string) => string} title */
export function orderGroups(groups, title) {
	return [...groups].sort((a, b) => {
		const [ia, ib] = [LAST.indexOf(a), LAST.indexOf(b)];
		if (ia !== ib) return ia - ib;
		return title(a).localeCompare(title(b));
	});
}
