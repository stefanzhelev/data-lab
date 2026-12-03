// The page's data: the JSON that `npm run sources` wrote from sources/bis-cpmi-payments/, which reads
// the dbt marts (dbt/models/bis-cpmi-payments/) from the Hugging Face S3 bucket.
import { split, tables } from '#lib/data.js';

export const _DIR = 'bis-cpmi-payments/fintech/cashless-payments';
export const _DEFAULT_COUNTRY = 'Brazil';

export async function load({ fetch }) {
	const [data, mix, trend] = await Promise.all([
		tables(fetch, _DIR, [
			'kpi',
			'per_person',
			'per_person_trend',
			'fast_trend',
			'instrument_mix',
			'cards_vs_cash',
			'cash_ranking',
			'cash_trend',
			'cheques_trend',
			'countries_table'
		]),
		// split by country (the dropdown): one file each
		split(fetch, `${_DIR}/country_mix`, { country: _DEFAULT_COUNTRY }),
		split(fetch, `${_DIR}/country_trend`, { country: _DEFAULT_COUNTRY })
	]);
	return { ...data, mix, trend };
}
