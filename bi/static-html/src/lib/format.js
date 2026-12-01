// Number formats for the components, by name (like Evidence's fmt), or any Intl options.
/** @type {Record<string, Intl.NumberFormatOptions>} */
const FORMATS = {
	num0: { maximumFractionDigits: 0 },
	num1: { minimumFractionDigits: 1, maximumFractionDigits: 1 },
	num2: { minimumFractionDigits: 2, maximumFractionDigits: 2 },
	num3: { minimumFractionDigits: 3, maximumFractionDigits: 3 },
	pct1: { style: 'percent', minimumFractionDigits: 1, maximumFractionDigits: 1 },
	pct0: { style: 'percent', maximumFractionDigits: 0 },
	eur2: { style: 'currency', currency: 'EUR', minimumFractionDigits: 2, maximumFractionDigits: 2 },
	eur3: { style: 'currency', currency: 'EUR', minimumFractionDigits: 3, maximumFractionDigits: 3 }
};

const cache = new Map();

/**
 * @param {number | null | undefined} value
 * @param {string | Intl.NumberFormatOptions} [fmt]
 * @param {{prefix?: string, suffix?: string, sign?: boolean}} [extra]
 */
export function format(value, fmt = 'num0', { prefix = '', suffix = '', sign = false } = {}) {
	if (value == null || Number.isNaN(value)) return '–';
	const key = typeof fmt === 'string' ? fmt : JSON.stringify(fmt);
	if (!cache.has(key)) {
		const options = typeof fmt === 'string' ? FORMATS[fmt] : fmt;
		cache.set(key, new Intl.NumberFormat('en-GB', options));
	}
	const text = cache.get(key).format(value);
	return `${sign && value > 0 ? '+' : ''}${prefix}${text}${suffix}`;
}
