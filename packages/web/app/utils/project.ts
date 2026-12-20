// Expose the common wording to pages via Nuxt's utility auto-imports.
export { homeTitle, tagline } from '@cafe-latte/shared/brand'

/** Public repository of the software. Every instance links to the same source code. */
export const sourceCode = {
  url: 'https://forge.apps.education.fr/hdelaunay/cafe-latte',
  host: 'La Forge des communs numériques éducatifs'
}

/** Shared trademark disclosure displayed alongside descriptions of the optional PRONOTE integration. */
export const pronoteNotice = 'PRONOTE est une marque déposée d’Index Éducation. Café Latte est un projet indépendant, sans affiliation avec Index Éducation.'

/** Default French description for social metadata when a page supplies no more specific summary. */
export const introduction = 'Préparez vos séances, retrouvez vos rendez-vous et gardez un œil sur votre semaine dans un même agenda.'
