// The page's data: the JSON that `npm run sources` wrote from sources/anthropic-economic-index/,
// which reads the dbt marts (dbt/models/anthropic-economic-index/) from the Hugging Face S3 bucket.
import { split, tables } from '#lib/data.js';

export const _DIR = 'anthropic-economic-index/ai/anthropic-economic-index';
export const _DEFAULT_SOURCE = 'Claude.ai';
export const _DEFAULT_COUNTRY = 'United States';

export async function load({ fetch }) {
	const [data, useCase, collaboration, tasksTop, countryTrend] = await Promise.all([
		tables(fetch, _DIR, [
			'kpi',
			'periods',
			'augmentation',
			'countries_share',
			'countries_per_capita',
			'us_states',
			'tasks_table',
			'profile',
			'countries_table'
		]),
		// split by source (the Claude.ai / 1P API buttons) or country (the dropdown): one file each
		split(fetch, `${_DIR}/use_case`, { source: _DEFAULT_SOURCE }),
		split(fetch, `${_DIR}/collaboration`, { source: _DEFAULT_SOURCE }),
		split(fetch, `${_DIR}/tasks_top`, { source: _DEFAULT_SOURCE }),
		split(fetch, `${_DIR}/country_trend`, { country: _DEFAULT_COUNTRY })
	]);
	return { ...data, useCase, collaboration, tasksTop, countryTrend };
}
