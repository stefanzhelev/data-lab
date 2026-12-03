// The page's data: the JSON that `npm run sources` wrote from sources/imf-financial-access/, which
// reads the dbt marts (dbt/models/imf-financial-access/) from the Hugging Face S3 bucket.
import { split, tables } from '#lib/data.js';

export const _DIR = 'imf-financial-access/fintech/financial-access';
export const _DEFAULT_COUNTRY = 'Kenya';
export const _DEFAULT_METRIC = 'Deposit accounts per 1,000 adults';

export async function load({ fetch }) {
	const [data, ranking, trend] = await Promise.all([
		tables(fetch, _DIR, [
			'kpi',
			'branches_atms',
			'accounts_trend',
			'metric_options',
			'mobile_money',
			'mobile_money_trend',
			'gender',
			'gender_trend',
			'countries_table'
		]),
		// split by metric and by country (the dropdowns): one file each
		split(fetch, `${_DIR}/ranking`, { metric: _DEFAULT_METRIC }),
		split(fetch, `${_DIR}/country_trend`, { country: _DEFAULT_COUNTRY })
	]);
	return { ...data, ranking, trend };
}
