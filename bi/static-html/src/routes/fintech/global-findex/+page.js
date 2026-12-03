// The page's data: the JSON that `npm run sources` wrote from sources/world-bank-findex/, which reads
// the dbt marts (dbt/models/world-bank-findex/) from the Hugging Face S3 bucket.
import { split, tables } from '#lib/data.js';

export const _DIR = 'world-bank-findex/fintech/global-findex';
export const _DEFAULT_COUNTRY = 'Kenya';
export const _DEFAULT_MEASURE = 'Account';
export const _DEFAULT_SPLIT = 'Women and men';

export async function load({ fetch }) {
	const [data, ranking, gapByCountry, trend, gaps] = await Promise.all([
		tables(fetch, _DIR, [
			'kpi',
			'accounts_trend',
			'mobile_money_trend',
			'mobile_money',
			'gaps_trend',
			'gap_options',
			'digital_trend',
			'payments_by_region',
			'emergency',
			'save_borrow',
			'connectivity',
			'indicator_options',
			'countries_table'
		]),
		// split by measure, by split of the adults and by country (the dropdowns): one file each
		split(fetch, `${_DIR}/ranking`, { measure: _DEFAULT_MEASURE }),
		split(fetch, `${_DIR}/gap_by_country`, { split: _DEFAULT_SPLIT }),
		split(fetch, `${_DIR}/country_trend`, { country: _DEFAULT_COUNTRY }),
		split(fetch, `${_DIR}/country_gaps`, { country: _DEFAULT_COUNTRY })
	]);
	return { ...data, ranking, gapByCountry, trend, gaps };
}
