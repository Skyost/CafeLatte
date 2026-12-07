/** Return a consistent API error for unsupported journal operations under this route prefix. */
export default defineEventHandler(() => problem(404, 'Opération de cahier de textes inconnue.'))
