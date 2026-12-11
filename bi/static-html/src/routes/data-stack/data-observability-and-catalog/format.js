// Times and durations on the Data Observability page, in UTC so the prerendered HTML and the
// hydrated page agree.

/** An ISO time as "6 Dec 09:47" (UTC), or '' when there is none. @param {string | null | undefined} iso */
export function when(iso) {
	if (!iso) return '';
	const d = new Date(iso);
	const day = d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', timeZone: 'UTC' });
	const time = d.toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit', timeZone: 'UTC' });
	return `${day} ${time}`;
}

/** Seconds as "9m 35s", "1h 02m" or "42s". @param {number | null | undefined} s */
export function duration(s) {
	if (s == null) return '';
	const m = Math.floor(s / 60);
	if (m >= 60) return `${Math.floor(m / 60)}h ${String(m % 60).padStart(2, '0')}m`;
	return m ? `${m}m ${String(Math.round(s % 60)).padStart(2, '0')}s` : `${Math.round(s)}s`;
}
