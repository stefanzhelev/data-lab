// Shared by the EU energy report's sections.
export { _DIR as DIR } from '../+page.js';

/** A Eurostat dataset's page in the Eurostat data browser. @param {string} code */
export const datasetUrl = (code) => `https://ec.europa.eu/eurostat/databrowser/view/${code}/default/table?lang=en`;
