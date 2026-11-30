// Placeholder cards for trying the gallery's filters and layout with a full catalog: open the
// index page with ?demo (e.g. http://localhost:3000/?demo). They are added in the browser
// only, so the build's prerender never sees them and the deployed page stays as it is.
// Every card links to the Example page and shows one of the real pages' thumbnails (`thumbOf`).

const topics = [
	'Energy', 'Practice', 'Finance', 'Climate science', 'Transport', 'Healthcare analytics',
	'Sports', 'Public sector budgets', 'Retail', 'Housing', 'Education', 'Agriculture'
];
const stacks = [
	['evidence', 'duckdb'], ['dbt', 'dagster'], ['ducklake', 'duckdb'], ['marimo', 'duckdb'],
	['observable', 'duckdb'], ['dbt', 'duckdb', 'evidence'], ['dagster', 'ducklake', 'dbt'],
	['evidence'], ['marimo'], ['observable', 'dbt']
];
const subjects = [
	'Monthly revenue', 'Grid carbon intensity', 'Bus punctuality', 'Hospital waiting times',
	'League standings', 'Council spending', 'Basket prices', 'Rent vs income', 'School results',
	'Crop yields', 'Wind capacity', 'Late payments', 'Rail ridership', 'Drought index'
];
const thumbs = ['/practice/customer-orders', '/energy/electricity-transition', '/example'];

export const demoCards = Array.from({ length: 27 }, (_, n) => {
	const topic = topics[(n * 5) % topics.length];
	const subject = subjects[n % subjects.length];
	return {
		title: `${subject} (demo ${n + 1})`,
		href: `/example#demo-${n + 1}`,
		thumbOf: thumbs[n % thumbs.length],
		// a few cards without a topic, like the real Example card
		topic: n % 9 === 8 ? undefined : topic,
		stack: stacks[(n * 3) % stacks.length],
		description: `Placeholder card about ${subject.toLowerCase()}, for testing the filters.`
	};
});
