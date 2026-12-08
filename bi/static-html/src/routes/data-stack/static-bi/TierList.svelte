<!--
	The tier list (tiers() in tools.js): one row per tier, S to D. Each row is the tier letter, a tile
	per tool (logo, name on up to two lines), then on the right two checks, BI as code and Static BI,
	under column headers. Kept sparse on purpose: the scores and the tiers' meaning are in the text
	around it (and a tile's tooltip is the tool's verdict). S to B hold the four static tools (both checks), C the alternatives that are code but
	need a server, D those that are neither. Empty tiers stay visible.

	Tier colours: the theme's terracotta ramp (palette.js brandRamp), strongest for S, with black or white text by
	contrast; D, neither check, is grey. A tile links to the tool's entry further up the page.

	`data-thumbnail` makes it the page's gallery card image (bi/thumbnails.py).
-->
<script>
	import { PALETTES } from '#lib/palette.js';
	import { theme } from '#lib/theme.svelte.js';
	import Logo from '#lib/Logo.svelte';
	import { tiers } from './tools.js';

	const rows = tiers();
	const CHECKS = /** @type {const} */ ([
		['code', 'BI as code'],
		['static', 'Static BI']
	]);

	/** Black or white, whichever has more contrast on a hex background. @param {string} hex */
	function ink(hex) {
		const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
		const lin = (/** @type {number} */ c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
		const l = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
		return 1.05 / (l + 0.05) > (l + 0.05) / 0.05 ? '#ffffff' : '#111111';
	}

	// The terracotta ramp (palette.js brandRamp, low to high): S gets the step furthest from the page
	// (deep on the light theme, pale on the dark), C the one closest. D is the muted grey.
	const fills = $derived.by(() => {
		const p = PALETTES[theme.mode];
		return [...p.brandRamp].reverse().concat(p.axis);
	});

	/** A name on two lines when it has two or more words: the first word, then the rest. @param {string} name */
	const lines = (name) => {
		const i = name.indexOf(' ');
		return i < 0 ? [name] : [name.slice(0, i), name.slice(i + 1)];
	};
</script>

<div class="tiers" role="table" aria-label="Tier list" data-thumbnail>
	<div class="tier-row head" role="row">
		<span role="columnheader" class="sr-only">Tier</span>
		<span role="columnheader" class="sr-only">Tools</span>
		{#each CHECKS as [key, name] (key)}<span role="columnheader" class="check-head">{name}</span>{/each}
	</div>
	{#each rows as row, i (row.tier)}
		<div class="tier-row tier" class:server={!row.static} role="row">
			<div class="label" role="rowheader" style:background={fills[i]} style:color={ink(fills[i])}>
				<span class="letter">{row.tier}</span>
			</div>
			<div class="tools" role="cell">
				{#each row.items as t (t.name)}
					<a class="tile" href={t.href} title={t.title}>
						<Logo key={t.key} size={40} />
						<span class="name">{#each lines(t.name) as line, j (j)}<span>{line}</span>{/each}</span>
					</a>
				{:else}
					<span class="empty">No tool in this tier</span>
				{/each}
			</div>
			{#each CHECKS as [key, name] (key)}
				<div class="check check-{key}" role="cell">
					<span class="box" class:on={row[key]} aria-hidden="true">
						{#if row[key]}
							<svg viewBox="0 0 16 16" width="14" height="14"><path d="M3.5 8.5l3 3 6-7" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" /></svg>
						{/if}
					</span>
					<span class="check-name">{name}</span>
					<span class="sr-only">{row[key] ? 'yes' : 'no'}</span>
				</div>
			{/each}
		</div>
	{/each}
</div>

<style>
	.tiers {
		--cols: 4.75rem minmax(0, 1fr) 6rem 6rem;
		display: grid;
		gap: 5px;
		margin-top: 0.75rem;
	}
	.tier-row {
		display: grid;
		grid-template-columns: var(--cols);
	}
	.head {
		font-size: 0.75rem;
		font-weight: 600;
		color: var(--muted);
	}
	.check-head {
		grid-column: 3;
		text-align: center;
	}
	.check-head + .check-head {
		grid-column: 4;
	}
	.tier {
		background: var(--surface);
		border: 1px solid var(--border);
		border-radius: 8px;
		overflow: hidden;
	}
	/* C and D need a server: set apart from the static tiers */
	.tier.server {
		border-style: dashed;
	}
	.tier:not(.server) + .tier.server {
		margin-top: 0.6rem;
	}
	.label {
		display: flex;
		flex-direction: column;
		align-items: center;
		justify-content: center;
		padding: 0.5rem 0;
	}
	.letter {
		font-size: 2.1rem;
		font-weight: 800;
		line-height: 1;
	}
	.tools {
		display: flex;
		flex-wrap: wrap;
		align-content: center;
		gap: 0.45rem;
		padding: 0.55rem 0.7rem;
	}
	.tile {
		display: inline-flex;
		align-items: center;
		gap: 0.6rem;
		min-height: 3.6rem;
		padding: 0.4rem 0.8rem 0.4rem 0.55rem;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--page);
		color: var(--text);
		text-decoration: none;
	}
	.tile:hover,
	.tile:focus-visible {
		border-color: var(--accent);
	}
	.name {
		display: flex;
		flex-direction: column;
		font-size: 0.875rem;
		font-weight: 650;
		line-height: 1.2;
		white-space: nowrap;
	}
	.empty {
		display: flex;
		align-items: center;
		flex: 1;
		min-height: 3.6rem;
		padding: 0 0.9rem;
		border: 1px dashed var(--border);
		border-radius: 8px;
		color: var(--muted);
		font-size: 0.8rem;
	}
	.check {
		display: flex;
		align-items: center;
		justify-content: center;
		gap: 0.4rem;
		border-left: 1px solid var(--border);
	}
	.box {
		display: grid;
		place-items: center;
		width: 22px;
		height: 22px;
		border: 2px solid var(--muted);
		border-radius: 5px;
		color: var(--surface);
	}
	.box.on {
		background: var(--accent);
		border-color: var(--accent);
	}
	.check-name {
		display: none;
		font-size: 0.75rem;
		color: var(--muted);
	}
	.sr-only {
		position: absolute;
		width: 1px;
		height: 1px;
		overflow: hidden;
		clip: rect(0 0 0 0);
		white-space: nowrap;
	}

	/* Narrow screens: the tier beside its tools, then the two checks (named) under them */
	@media (max-width: 40rem) {
		.head {
			display: none;
		}
		.tier-row {
			grid-template-columns: 4rem repeat(2, minmax(0, 1fr));
			grid-template-areas: 'label tools tools' 'label code static';
		}
		.label {
			grid-area: label;
		}
		.tools {
			grid-area: tools;
		}
		.check {
			justify-content: flex-start;
			padding: 0.45rem 0.8rem;
			border-left: none;
			border-top: 1px solid var(--border);
		}
		.check-code {
			grid-area: code;
		}
		.check-static {
			grid-area: static;
		}
		.check-name {
			display: inline;
		}
	}
</style>
