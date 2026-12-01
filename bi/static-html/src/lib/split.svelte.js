// The current result of a split query (see `-- split:` in scripts/sources.mjs) for a selection
// that the page's controls change: fetches the selection's file and keeps showing the previous
// one until it arrives.
//
//   let country = $state('Poland');
//   const mix = useSplit(() => [`${DIR}/balances/mix`, data.mix], () => ({ country }));
//   ... mix.table
//
// The first function gives the query's path and what split() in data.js loaded for the default
// selection (functions, so props are read when needed). Call during component initialisation (it
// uses $effect).
import { findFile, table as fetchTable } from './data.js';

/** @typedef {{index: import('./data.js').Table, table: import('./data.js').Table, selection: Record<string, any>}} Loaded */

/**
 * @param {() => [string, Loaded]} source
 * @param {() => Record<string, any>} selection
 */
export function useSplit(source, selection) {
	const [, first] = source();
	let current = $state.raw(first.table);
	let shown = JSON.stringify(first.selection);

	$effect(() => {
		const [path, initial] = source();
		const want = selection();
		const key = JSON.stringify(want);
		if (key === shown) return;
		const file = findFile(initial.index, want);
		if (!file) return;
		fetchTable(fetch, `${path}/${file}`).then((t) => {
			if (JSON.stringify(selection()) !== key) return; // picked something else meanwhile
			current = t;
			shown = key;
		});
	});

	return {
		get table() {
			return current;
		}
	};
}
