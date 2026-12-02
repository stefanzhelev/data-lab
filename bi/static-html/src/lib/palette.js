// Chart colours per theme. The categorical slots are a validated colourblind-safe order: assign
// them in order, by entity (a source keeps its colour on every chart), never cycled past 8.
// Sequential = one hue (blue), low values close to the surface.
// `brand` is the site's terracotta (the yleet logo colour, #e2725b; deeper on the light theme), for
// charts with a single series, where colour carries no identity: the categorical slots stay as they
// are, since slot 0 (blue) is Coal on every energy chart. `brandRamp` is a four-step terracotta
// ordinal ramp, low to high, light end close to the surface (the tier list). Both validated with
// the dataviz skill's validate_palette.js (--ordinal) against each theme's surface.
export const PALETTES = {
	light: {
		surface: '#ffffff',
		text: '#191919',
		muted: '#666666',
		grid: '#e7e7e7',
		axis: '#c2c2c2',
		series: ['#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac', '#008a17', '#6a4ce2', '#ec4647'],
		sequential: ['#cce3fd', '#9dc8f7', '#6aabf1', '#338ced', '#2370cd', '#1757ac', '#0e3d7e'],
		brand: '#c4553f',
		brandRamp: ['#ee9f8a', '#c4553f', '#a2412e', '#7a2f20']
	},
	dark: {
		surface: '#191919',
		text: '#efefef',
		muted: '#9c9c9c',
		grid: '#303030',
		axis: '#474747',
		series: ['#338ced', '#e76624', '#00a888', '#d28e05', '#e24d8b', '#0aac23', '#9887ef', '#eb6263'],
		sequential: ['#0e3d7e', '#1757ac', '#2370cd', '#338ced', '#6aabf1', '#9dc8f7', '#cce3fd'],
		brand: '#e2725b',
		brandRamp: ['#a2412e', '#e2725b', '#ee9f8a', '#f5c3b5']
	}
};

/** @typedef {typeof PALETTES.dark} Palette */
