<!--
	"On this page", like Evidence's: the page's sections (its <h2>s) in a sticky column on the right
	of a dashboard, with the subsections (<h3>s) of the section being read. The heading being read is
	highlighted; clicking one jumps to it. Built from the headings in <main> after every navigation,
	so pages need nothing for it; headings without an id get one from their text.
	Shown on wide screens only (the layout's grid, +layout.svelte).
-->
<script>
	import { afterNavigate } from '$app/navigation';

	/** @typedef {{id: string, text: string, level: 2 | 3, section: string}} Item */
	/** @type {Item[]} */
	let items = $state([]);
	let active = $state('');
	/** @type {HTMLElement[]} */
	let headings = [];

	const slug = (/** @type {string} */ s) =>
		s
			.toLowerCase()
			.normalize('NFKD')
			.replace(/[̀-ͯ]/g, '')
			.replace(/[^a-z0-9]+/g, '-')
			.replace(/^-|-$/g, '') || 'section';

	function scan() {
		headings = /** @type {HTMLElement[]} */ ([...document.querySelectorAll('main h2, main h3')]);
		const used = new Set(headings.map((h) => h.id).filter(Boolean));
		let section = '';
		items = headings.map((h) => {
			if (!h.id) {
				let id = slug(h.textContent ?? '');
				// the EU report has a "Datasets" heading in every section: prefix the section's id
				if (h.tagName === 'H3' && section) id = `${section}-${id}`;
				for (let n = 2; used.has(id); n++) id = `${slug(h.textContent ?? '')}-${n}`;
				used.add(id);
				h.id = id;
			}
			const level = h.tagName === 'H2' ? 2 : 3;
			if (level === 2) section = h.id;
			return { id: h.id, text: (h.textContent ?? '').trim(), level, section };
		});
		update();
	}

	// the last heading above the top fifth of the window is the one being read
	function update() {
		const line = 120;
		let current = headings[0]?.id ?? '';
		for (const h of headings) {
			if (h.getBoundingClientRect().top <= line) current = h.id;
			else break;
		}
		// at the very bottom, the last heading (it may never reach the line)
		if (innerHeight + scrollY >= document.documentElement.scrollHeight - 2) current = headings.at(-1)?.id ?? current;
		active = current;
	}

	let frame = 0;
	const onScroll = () => {
		cancelAnimationFrame(frame);
		frame = requestAnimationFrame(update);
	};

	afterNavigate(() => scan());

	const activeSection = $derived(items.find((i) => i.id === active)?.section ?? '');
	const shown = $derived(items.filter((i) => i.level === 2 || i.section === activeSection));
</script>

<svelte:window onscroll={onScroll} onresize={onScroll} />

{#if items.length > 1}
	<nav class="on-this-page" aria-label="On this page">
		<p>On this page</p>
		<ul>
			{#each shown as item (item.id)}
				<li class:sub={item.level === 3}>
					<a href="#{item.id}" class:active={item.id === active || (item.level === 2 && item.id === activeSection)}
						aria-current={item.id === active ? 'location' : undefined}>{item.text}</a
					>
				</li>
			{/each}
		</ul>
	</nav>
{/if}

<style>
	.on-this-page {
		position: sticky;
		top: 4.5rem;
		max-height: calc(100vh - 6rem);
		overflow-y: auto;
		font-size: 0.85rem;
		line-height: 1.3;
	}
	p {
		margin: 0 0 0.6rem;
		font-weight: 600;
		color: var(--text);
	}
	ul {
		margin: 0;
		padding: 0;
		list-style: none;
		border-left: 1px solid var(--border);
	}
	li a {
		display: block;
		margin-left: -1px;
		padding: 0.25rem 0 0.25rem 0.75rem;
		border-left: 2px solid transparent;
		color: var(--muted);
		text-decoration: none;
	}
	li.sub a {
		padding-left: 1.5rem;
		font-size: 0.8rem;
	}
	li a:hover {
		color: var(--text);
	}
	li a.active {
		color: var(--accent);
	}
	li a[aria-current='location'] {
		border-left-color: var(--accent);
	}
</style>
