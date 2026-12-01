// The light/dark theme: dark by default, toggled in the header, remembered in localStorage.
// app.html applies the saved choice before the page paints. The source of truth is
// html[data-theme]; theme.mode follows it (also when something else sets it, like
// bi/thumbnails.py), so the charts redraw in the theme's palette (src/lib/palette.js).
import { browser } from '$app/env';

const KEY = 'data-lab-theme';
const root = browser ? document.documentElement : null;
/** @returns {'light' | 'dark'} */
const current = () => (root?.dataset.theme === 'light' ? 'light' : 'dark');

export const theme = $state({ mode: current() });

if (root) {
	new MutationObserver(() => (theme.mode = current())).observe(root, { attributeFilter: ['data-theme'] });
}

export function toggleTheme() {
	if (!root) return;
	root.dataset.theme = current() === 'dark' ? 'light' : 'dark';
	try {
		localStorage.setItem(KEY, root.dataset.theme);
	} catch (e) {}
}
