import { fileURLToPath } from 'node:url'
import { httpOrigin } from '@cafe-latte/web/origin'
import { buildOfflineWorker } from './scripts/offline'
import loadConfig from './cafe-latte.config'
import manifest from './package.json' with { type: 'json' }

const config = loadConfig()

/**
 * Notebook application built on the shared web layer. Public links are fixed at build time. Nitro
 * serves the API and scheduled tasks on the chosen platform.
 */
export default defineNuxtConfig({
  extends: ['@cafe-latte/web'],
  app: {
    head: {
      link: [{ rel: 'manifest', href: '/manifest.webmanifest' }],
      script: [{
        // Apply the appearance chosen in Mon compte before the first paint. See useTheme.
        innerHTML: 'try{var t=localStorage.getItem("cafe-latte.theme");if(t==="light"||t==="dark")document.documentElement.dataset.theme=t}catch(e){}'
      }]
    }
  },
  css: ['~/assets/styles/main.scss'],
  appConfig: {
    /** Version of the notebook bundle in use, also available when opened offline. */
    carnetVersion: manifest.version,
    origin: httpOrigin(config.url),
    siteOrigin: httpOrigin(config.siteOrigin)
  },
  runtimeConfig: {
    public: {
      sentryDsn: ''
    }
  },
  routeRules: {
    // With robots.txt, this header keeps the private application out of search results.
    '/**': { headers: { 'X-Robots-Tag': 'noindex, nofollow' } },
    '/': { redirect: '/carnet' },
    '/carnet-offline.js': { headers: { 'Cache-Control': 'no-cache' } },
    '/connexion': { ssr: false },
    '/inscription': { ssr: false },
    '/carnet': { ssr: false },
    '/carnet/**': { ssr: false },
    '/api/**': {
      headers: {
        'Cache-Control': 'no-store',
        'Referrer-Policy': 'no-referrer',
        'X-Content-Type-Options': 'nosniff'
      }
    }
  },
  nitro: {
    experimental: {
      tasks: true
    },
    // Both tasks may share one expression, which Cloudflare then triggers once.
    scheduledTasks: config.calendar.refreshCron && config.calendar.refreshCron !== config.cleanupCron
      ? { [config.cleanupCron]: 'db:cleanup', [config.calendar.refreshCron]: 'calendar:refresh' }
      : { [config.cleanupCron]: config.calendar.refreshCron ? ['db:cleanup', 'calendar:refresh'] : 'db:cleanup' },
    cloudflare: {
      // Enable Node APIs when Nitro builds a Worker.
      nodeCompat: true
    },
    // Forge registers its algorithms when each CommonJS module is evaluated.
    moduleSideEffects: ['node-forge/']
  },
  vite: {
    // Loading an agenda route for the first time must not restart the page after sign-in.
    optimizeDeps: {
      include: [
        '@js-temporal/polyfill', '@lucide/vue', 'entities', 'htmlparser2', 'ical.js', 'jsqr',
        'pdfmake/build/pdfmake.min', 'pdfmake/build/vfs_fonts',
        'prosemirror-commands', 'prosemirror-history', 'prosemirror-keymap', 'prosemirror-model',
        'prosemirror-schema-list', 'prosemirror-state', 'prosemirror-view'
      ]
    }
  },
  hooks: {
    'nitro:build:public-assets': nitro => buildOfflineWorker(nitro.options.output.publicDir)
  },
  // The isolated dev workspace serves the original sources and their TypeScript project.
  typesDir: fileURLToPath(new URL('./.nuxt', import.meta.url))
})
