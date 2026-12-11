import { httpOrigin } from '@cafe-latte/web/origin'

const origin = httpOrigin(process.env.CAFELATTE_SITE_ORIGIN)
const carnetOrigin = httpOrigin(process.env.CAFELATTE_CARNET_ORIGIN
  || (process.env.NODE_ENV === 'development' ? 'http://localhost:3000' : ''))
// On a shared domain the reverse proxy serves these paths directly from the notebook.
const legalRedirects = new Map<string, string>()
if (carnetOrigin && carnetOrigin !== origin) {
  for (const path of ['/conditions', '/confidentialite']) {
    legalRedirects.set(path, carnetOrigin + path)
  }
}

/**
 * Generate the public site as static files. A separate notebook origin enables
 * static redirects for the legal pages. On a shared origin the reverse proxy
 * can route those paths directly to the notebook. A configured website origin
 * also enables canonical URLs and the sitemap.
 */
export default defineNuxtConfig({
  extends: ['@cafe-latte/web'],
  modules: ['@nuxtjs/robots', ...(origin ? ['@nuxtjs/sitemap'] : [])],
  app: { buildAssetsDir: '/_vitrine/' },
  css: ['~/assets/styles/main.scss'],
  site: { name: 'Café Latte', defaultLocale: 'fr', ...(origin && { url: origin }) },
  appConfig: { origin, carnetOrigin },
  routeRules: Object.fromEntries(Array.from(legalRedirects, ([path, to]) => [
    path, { redirect: { to, statusCode: 308 }, sitemap: false }
  ])),
  nitro: {
    prerender: {
      crawlLinks: false,
      routes: ['/', '/tarifs', '/faq', '/robots.txt', ...legalRedirects.keys()]
    },
    hooks: {
      // Static hosts cannot send a Location header. Preserve bookmarks including their section.
      'prerender:generate'(page) {
        const target = legalRedirects.get(page.route)
        if (!target) {
          return
        }
        page.contents = `<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><title>Redirection vers le carnet · Café Latte</title>
<link rel="canonical" href="${target}">
<script>location.replace(document.querySelector('link[rel="canonical"]').href + location.search + location.hash)</script>
<noscript><meta http-equiv="refresh" content="0;url=${target}"></noscript></head>
<body><a href="${target}">Consulter cette page sur le carnet</a></body></html>`
      }
    }
  }
})
