import { createRequire } from 'node:module'
import { dirname } from 'node:path'
import { homeTitle, touchIcon } from '@cafe-latte/shared/brand'
import { palette } from '@cafe-latte/shared/palette'
import { introduction } from './app/utils/project'
import manifest from '../../package.json' with { type: 'json' }

/**
 * Nuxt layer extended by the static vitrine and the interactive carnet.
 * Provides public asset URLs, typography, component names and the OpenVue
 * preset. Each application supplies its own routes and deployment origin.
 */
export default defineNuxtConfig({
  modules: ['@nuxt/fonts', '@nuxt/eslint', '@openvue/nuxt-module'],
  devtools: {
    enabled: false
  },
  app: {
    head: {
      title: 'Café Latte',
      htmlAttrs: {
        lang: 'fr'
      },
      link: [
        { rel: 'icon', type: 'image/x-icon', sizes: '16x16 32x32', href: '/favicon.ico' },
        { rel: 'icon', type: 'image/svg+xml', sizes: 'any', href: '/favicon.svg' },
        { rel: 'apple-touch-icon', sizes: `${touchIcon.size}x${touchIcon.size}`, href: touchIcon.src }
      ],
      meta: [
        { name: 'theme-color', content: palette.light.espresso },
        { property: 'og:site_name', content: 'Café Latte' },
        { property: 'og:type', content: 'website' },
        { property: 'og:locale', content: 'fr_FR' },
        { property: 'og:title', content: homeTitle },
        { property: 'og:description', content: introduction },
        { name: 'twitter:card', content: 'summary_large_image' }
      ]
    }
  },
  // Each application states its own public origin and, when the other one runs elsewhere, how to reach it.
  appConfig: {
    /** Shared release number embedded at build time, also available offline. */
    cafeLatteVersion: manifest.version,
    /** Public origin of this application for canonical and social links. */
    origin: '',
    /** Public website linked from the carnet. An empty value selects its standalone navigation. */
    siteOrigin: '',
    /** Notebook origin used for public API calls and links. Empty uses same-origin paths. */
    carnetOrigin: ''
  },
  // Serve font faces in the stylesheet. The inline font hook expects string-only head entries.
  features: { inlineStyles: false },
  compatibilityDate: '2026-03-01',
  nitro: {
    // The logos come from the shared package, wherever the package manager installs it.
    publicAssets: [{ dir: dirname(createRequire(import.meta.url).resolve('@cafe-latte/shared/brand/icon.svg')), baseURL: '/brand', fallthrough: true }]
  },
  hooks: {
    // Components are named after their file in every layer, whatever folder groups them.
    'components:dirs'(dirs) {
      for (const dir of dirs) {
        if (typeof dir === 'object') {
          dir.pathPrefix = false
        }
      }
    }
  },
  // The root ESLint configuration extends the one generated for the carnet.
  eslint: {
    config: {
      stylistic: true,
      configFile: '.nuxt/eslint.config.mjs'
    }
  },
  // The fonts are downloaded at build time and served by the instance, without any request to Google.
  fonts: {
    // The families are named in custom properties such as `--sans`, not directly in `font-family`.
    processCSSVariables: true,
    defaults: {
      subsets: ['latin', 'latin-ext']
    },
    families: [
      { name: 'DM Sans', provider: 'google', weights: ['100 1000'] },
      { name: 'DM Serif Text', provider: 'google', weights: [400] },
      // The public website keeps a condensed display cut for its titles and the wordmark.
      {
        name: 'Bricolage Grotesque',
        provider: 'google',
        weights: ['400 800'],
        providerOptions: {
          google: { experimental: { variableAxis: { opsz: [[12, 96]], wdth: [[75, 100]] } } }
        }
      }
    ]
  },
  primevue: {
    autoImport: false,
    components: { include: ['Button', 'InputText', 'Textarea', 'Message', 'Checkbox', 'SelectButton'] },
    directives: { include: [] },
    composables: { include: [] },
    options: { unstyled: true },
    importPT: { as: 'latte', from: '@cafe-latte/web/openvue' }
  }
})
