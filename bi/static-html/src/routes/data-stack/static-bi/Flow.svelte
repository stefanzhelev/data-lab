<script>
	// Dynamic BI (imported data or a live connection) vs static BI: the approach, who authors, where the data
	// lives, where the queries run, what gets delivered and who reads it. The step where queries run is
	// highlighted in each row: at view time on a BI server, or once at build time.
	// HTML and CSS rather than SVG, so the text keeps its size: rows flow left to right on a wide figure; on a
	// narrow one (a container query, not the viewport) it turns on its side, with the approaches as three
	// columns and the steps flowing down under their headings. --col and --at place the cells for that.
	const COLS = ['Author', 'Data lives', 'Queries run', 'Delivered', 'Reader'];
	const HOT = 2; // index in COLS of the step that is highlighted

	const ROWS = [
		{
			name: 'Dynamic BI, imported data',
			tools: 'Power BI Import, Tableau extracts',
			steps: [
				'An analyst builds the report in a BI tool',
				'A copy, imported into the BI model and refreshed',
				'Each view, filter and click queries the imported copy',
				'A report on the BI server',
				'A signed-in viewer'
			]
		},
		{
			name: 'Dynamic BI, live connection',
			tools: 'Power BI DirectQuery, Tableau live',
			steps: [
				'An analyst builds the report in a BI tool',
				'Stays in the warehouse',
				'Each view, filter and click queries the warehouse',
				'A report on the BI server',
				'A signed-in viewer'
			]
		},
		{
			name: 'Static BI',
			tools: 'dashboards as code',
			steps: [
				'Anyone asks an AI agent; the code is saved in Git',
				'Warehouse, lake or files',
				'Once, at build time, exporting only what charts need',
				'HTML and small JSON files on any web host or CDN',
				'Any browser draws the charts and toggles locally'
			]
		}
	];
</script>

<figure class="flow" aria-label="Dynamic BI queries an imported copy or a live warehouse while people read; static BI runs the queries once at build time and serves files.">
	<div class="grid">
		<div class="head" aria-hidden="true">
			<span class="approach-head">Approach</span>
			{#each COLS as col, i (col)}<span class="step-head" style:--at={3 + 2 * i}>{col}</span>{/each}
		</div>
		{#each ROWS as row, r (row.name)}
			<div class="row" style:--col={r + 1}>
				<div class="cell approach">
					<strong>{row.name}</strong>
					<span class="tools">{row.tools}</span>
				</div>
				{#each row.steps as step, i (i)}
					<div class="cell step" class:hot={i === HOT} style:--at={4 + 2 * i}>
						{step}
					</div>
				{/each}
			</div>
		{/each}
	</div>
</figure>

<style>
	.flow {
		margin: 1.25rem 0 1.5rem;
		padding: 1rem;
		border: 1px solid var(--border);
		border-radius: 10px;
		background: var(--surface);
		container-type: inline-size;
	}
	.grid {
		--gap: 1.5rem;
		display: grid;
		gap: 1rem;
		font-size: 0.85rem;
		line-height: 1.35;
	}
	.head,
	.row {
		display: grid;
		grid-template-columns: repeat(6, minmax(0, 1fr));
		column-gap: var(--gap);
	}
	.head span {
		text-align: center;
		font-size: 0.72rem;
		text-transform: uppercase;
		letter-spacing: 0.06em;
		color: var(--muted);
	}
	.cell {
		position: relative;
		display: flex;
		flex-direction: column;
		justify-content: center;
		min-height: 5.75rem;
		padding: 0.6rem 0.65rem;
		text-align: center;
		border: 1.5px solid var(--border);
		border-radius: 8px;
		background: var(--page);
	}
	.approach {
		gap: 0.2rem;
		border-color: var(--muted);
		background: var(--surface);
	}
	.tools {
		font-size: 0.75rem;
		color: var(--muted);
	}
	.hot {
		border: 2px solid var(--accent);
		font-weight: 600;
	}
	/* The arrow into each step: a line across the gap and a head at its end. */
	.step::before,
	.step::after {
		content: '';
		position: absolute;
		top: 50%;
	}
	.step::before {
		left: calc(-1 * var(--gap) + 0.2rem);
		width: calc(var(--gap) - 0.6rem);
		height: 1.5px;
		background: var(--muted);
		transform: translateY(-50%);
	}
	.step::after {
		left: -0.45rem;
		border: 0.3rem solid transparent;
		border-left: 0.4rem solid var(--muted);
		border-right-width: 0;
		transform: translateY(-50%);
	}

	/* Narrow: on its side. The approaches are three columns, and each step is a heading across all three
	   followed by one cell per approach, so the whole figure stays about as tall as a phone screen or two. */
	@container (max-width: 52rem) {
		.grid {
			grid-template-columns: repeat(3, minmax(0, 1fr));
			gap: 0.45rem;
			font-size: 0.8rem;
		}
		.head,
		.row {
			display: contents;
		}
		.approach-head {
			grid-column: 1 / -1;
			grid-row: 1;
		}
		.step-head {
			grid-column: 1 / -1;
			grid-row: var(--at);
			margin-top: 0.35rem;
		}
		.step-head::before {
			content: '↓ ';
		}
		.approach {
			grid-column: var(--col);
			grid-row: 2;
			justify-content: flex-start;
		}
		.step {
			grid-column: var(--col);
			grid-row: var(--at);
			min-height: 0;
			padding: 0.5rem 0.45rem;
		}
		.cell {
			min-height: 0;
		}
		.step::before,
		.step::after {
			display: none;
		}
	}
</style>
