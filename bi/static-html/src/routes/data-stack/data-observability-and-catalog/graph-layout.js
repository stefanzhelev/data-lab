// The lineage graph's layout: where each asset, group and edge goes. A port of Dagster's
// js_modules/ui-core/src/asset-graph/layout.ts (layoutAssetGraph, its horizontal config and node sizes),
// Copyright Dagster Labs, Apache License 2.0 (https://github.com/dagster-io/dagster/blob/master/LICENSE).
// Changes: plain JavaScript; one level of groups (Dagster nests them by code location and path); no
// compaction pass (compactLayout.ts) and no links to assets outside the graph, which a filtered
// graph of whole groups never has; a positive node gap, as the nodes here are drawn at their full
// layout height; and groups that share no edge are laid out apart and packed in rows (packGroups),
// where Dagster's single dagre pass stacks them all in one column.
import dagre from '@dagrejs/dagre';

const MARGIN = 100;
const GROUP_PADDING_X = 15;
export const ASSET_NODE_WIDTH = 320;
export const COLLAPSED_GROUP_HEIGHT = 110;
export const ASSET_NODE_ROW_HEIGHT = 25;
/**
 * The rows of an asset's card (Dagster's "facets", AssetCard.svelte): description, latest event, asset
 * checks, partitions, automation, status, and the kind tags under it.
 */
export const ASSET_NODE_FACETS = 7;
export const ASSET_NODE_HEIGHT = 50 + ASSET_NODE_ROW_HEIGHT * ASSET_NODE_FACETS;

const CONFIG = {
	ranker: 'tight-tree',
	marginx: MARGIN,
	marginy: MARGIN,
	ranksep: 60,
	rankdir: 'LR',
	edgesep: 90,
	nodesep: 16,
	groupPaddingTop: 65,
	groupPaddingBottom: 16
};

/** @typedef {{x: number, y: number, width: number, height: number}} Bounds */
/** @typedef {{x: number, y: number}} Point */
/** @typedef {{from: Point, to: Point, fromId: string, toId: string}} Edge */
/** @typedef {{id: string, group: string, upstream: string[], [k: string]: any}} Asset */
/** @typedef {{id: string, group: string, bounds: Bounds, expanded: boolean}} GroupLayout */
/** @typedef {{width: number, height: number, nodes: Record<string, {id: string, bounds: Bounds}>, groups: Record<string, GroupLayout>, edges: Edge[]}} Layout */

/** A group's id in the graph, apart from the assets' ids. @param {string} group */
export const groupId = (group) => `group:${group}`;

/**
 * Lay out the assets, their groups drawn as boxes when there is more than one group (Dagster's
 * "if-varied"); a group not in `expanded` is one box standing in for all its assets. `aspect` is the
 * viewport's width / height, which the packed groups' rows aim for.
 * @param {Asset[]} assets
 * @param {Set<string>} expanded group names
 * @param {number} [aspect]
 * @returns {Layout}
 */
export function layoutAssetGraph(assets, expanded, aspect = 1.7) {
	const groupNames = [...new Set(assets.map((a) => a.group))];
	const groupOf = new Map(assets.map((a) => [a.id, a.group]));
	const crossing = assets.some((a) => a.upstream.some((u) => groupOf.has(u) && groupOf.get(u) !== a.group));
	if (groupNames.length < 2 || crossing) return dagreLayout(assets, expanded, groupNames.length > 1);
	const parts = groupNames.map((name) => dagreLayout(assets.filter((a) => a.group === name), expanded, true));
	return packGroups(parts, aspect);
}

/** @param {Asset[]} assets @param {Set<string>} expanded @param {boolean} grouped */
function dagreLayout(assets, expanded, grouped) {
	try {
		return layout(assets, expanded, grouped, 'tight-tree');
	} catch {
		// tight-tree throws on some grouped graphs; Dagster retries with network-simplex
		return layout(assets, expanded, grouped, 'network-simplex');
	}
}

const PACK_GAP = 48;

/**
 * Groups laid out apart, placed left to right in rows (shelves) about as wide as the viewport's shape
 * asks for, in their order. Each part's group box is moved to its place, with its assets and edges.
 * @param {Layout[]} parts
 * @param {number} aspect
 * @returns {Layout}
 */
function packGroups(parts, aspect) {
	const boxes = parts.map((p) => {
		const b = Object.values(p.groups)[0].bounds;
		return { part: p, b };
	});
	const area = boxes.reduce((s, { b }) => s + (b.width + PACK_GAP) * (b.height + PACK_GAP), 0);
	const rowWidth = Math.max(Math.max(...boxes.map(({ b }) => b.width)), Math.sqrt(area * aspect));

	/** @type {Layout} */
	const out = { nodes: {}, groups: {}, edges: [], width: 1, height: 1 };
	let x = MARGIN;
	let y = MARGIN;
	let rowHeight = 0;
	for (const { part, b } of boxes) {
		if (x > MARGIN && x - MARGIN + b.width > rowWidth) {
			x = MARGIN;
			y += rowHeight + PACK_GAP;
			rowHeight = 0;
		}
		const dx = x - b.x;
		const dy = y - b.y;
		const move = (/** @type {Bounds} */ r) => ({ ...r, x: r.x + dx, y: r.y + dy });
		for (const [id, n] of Object.entries(part.nodes)) out.nodes[id] = { id, bounds: move(n.bounds) };
		for (const [id, g] of Object.entries(part.groups)) out.groups[id] = { ...g, bounds: move(g.bounds) };
		for (const e of part.edges) {
			out.edges.push({ ...e, from: { x: e.from.x + dx, y: e.from.y + dy }, to: { x: e.to.x + dx, y: e.to.y + dy } });
		}
		out.width = Math.max(out.width, x + b.width + MARGIN);
		out.height = Math.max(out.height, y + b.height + MARGIN);
		x += b.width + PACK_GAP;
		rowHeight = Math.max(rowHeight, b.height);
	}
	return out;
}

/** @param {Asset[]} assets @param {Set<string>} expanded @param {boolean} grouped @param {string} ranker @returns {Layout} */
function layout(assets, expanded, grouped, ranker) {
	const g = new dagre.graphlib.Graph({ compound: true });
	g.setGraph({ ...CONFIG, ranker });
	g.setDefaultEdgeLabel(() => ({}));

	const ids = new Set(assets.map((a) => a.id));
	const groupNames = [...new Set(assets.map((a) => a.group))];
	const isOpen = (/** @type {string} */ group) => !grouped || expanded.has(group);

	/** @type {Record<string, GroupLayout>} */
	const groups = {};
	if (grouped) {
		for (const name of groupNames) {
			const id = groupId(name);
			groups[id] = { id, group: name, bounds: { x: 0, y: 0, width: 0, height: 0 }, expanded: expanded.has(name) };
			// an expanded group is a dagre cluster; a collapsed one, a node of its own
			g.setNode(id, expanded.has(name) ? { borderType: 'borderRight' } : { width: ASSET_NODE_WIDTH, height: COLLAPSED_GROUP_HEIGHT });
		}
	}
	for (const a of assets) {
		if (!isOpen(a.group)) continue;
		g.setNode(a.id, { width: ASSET_NODE_WIDTH, height: ASSET_NODE_HEIGHT });
		if (grouped) g.setParent(a.id, groupId(a.group));
	}

	// an edge to or from an asset in a collapsed group goes to the group's box
	const groupOf = new Map(assets.map((a) => [a.id, a.group]));
	const endpoint = (/** @type {string} */ id) => {
		const group = /** @type {string} */ (groupOf.get(id));
		return isOpen(group) ? id : groupId(group);
	};
	for (const a of assets) {
		for (const up of a.upstream) {
			if (!ids.has(up)) continue;
			const v = endpoint(up);
			const w = endpoint(a.id);
			if (v !== w) g.setEdge({ v, w }, { weight: 1 });
		}
	}

	dagre.layout(g);

	let maxWidth = 1;
	let maxHeight = 1;
	/** @type {Layout['nodes']} */
	const nodes = {};
	for (const id of g.nodes()) {
		const n = g.node(id);
		if (!n?.x || !n?.width) continue;
		const bounds = { x: n.x - n.width / 2, y: n.y - n.height / 2, width: n.width, height: n.height };
		if (!groups[id]) nodes[id] = { id, bounds };
		else if (!groups[id].expanded) groups[id].bounds = bounds;
		maxWidth = Math.max(maxWidth, n.x + n.width / 2);
		maxHeight = Math.max(maxHeight, n.y + n.height / 2);
	}

	// an expanded group's box: around its assets, with room for its title bar
	for (const a of assets) {
		const group = groups[groupId(a.group)];
		const node = nodes[a.id];
		if (!group?.expanded || !node) continue;
		group.bounds = group.bounds.width === 0 ? { ...node.bounds } : extendBounds(group.bounds, node.bounds);
	}
	for (const group of Object.values(groups)) {
		if (group.expanded && group.bounds.width > 0) {
			group.bounds = padBounds(group.bounds, { x: GROUP_PADDING_X, top: CONFIG.groupPaddingTop, bottom: CONFIG.groupPaddingBottom });
		}
	}

	// edges from the right middle of one box to the left middle of the next (not dagre's points)
	/** @type {Edge[]} */
	const edges = [];
	for (const e of g.edges()) {
		const v = g.node(e.v);
		const w = g.node(e.w);
		if (!v || !w) continue;
		edges.push({ from: { x: v.x + v.width / 2, y: v.y }, fromId: e.v, to: { x: w.x - w.width / 2 - 5, y: w.y }, toId: e.w });
	}

	return { nodes, edges, groups, width: maxWidth + MARGIN, height: maxHeight + MARGIN };
}

/** @param {Bounds} a @param {{x: number, top: number, bottom: number}} p @returns {Bounds} */
const padBounds = (a, p) => ({ x: a.x - p.x, y: a.y - p.top, width: a.width + p.x * 2, height: a.height + p.top + p.bottom });

/** @param {Bounds} a @param {Bounds} b @returns {Bounds} */
function extendBounds(a, b) {
	const x = Math.min(a.x, b.x);
	const y = Math.min(a.y, b.y);
	return { x, y, width: Math.max(a.x + a.width, b.x + b.width) - x, height: Math.max(a.y + a.height, b.y + b.height) - y };
}

/**
 * An edge's SVG path, a horizontal diagonal (the cubic curve of visx's pathHorizontalDiagonal, which
 * Dagster draws its edges with).
 * @param {Edge} e
 */
export function edgePath({ from, to }) {
	const mx = (from.x + to.x) / 2;
	return `M${from.x},${from.y}C${mx},${from.y} ${mx},${to.y} ${to.x},${to.y}`;
}

/**
 * Everything upstream and downstream of an asset, itself included: what selecting it lights up.
 * @param {string} id
 * @param {Map<string, string[]>} up asset -> its upstream assets
 * @param {Map<string, string[]>} down asset -> its downstream assets
 */
export function lineageOf(id, up, down) {
	const seen = new Set([id]);
	for (const graph of [up, down]) {
		const stack = [id];
		while (stack.length) {
			for (const next of graph.get(/** @type {string} */ (stack.pop())) ?? []) {
				if (!seen.has(next)) {
					seen.add(next);
					stack.push(next);
				}
			}
		}
	}
	return seen;
}
