import { fileURLToPath } from 'node:url'
import { httpOrigin } from '@cafe-latte/web/origin'
import loadConfig from './cafe-latte.config'

const config = loadConfig()

export default defineNuxtConfig({
  extends: ['@cafe-latte/web'],
  modules: ['@openvue/nuxt-module'],
  app: {
    head: {
      script: [{
        // Apply the appearance chosen in Mon compte before the first paint. See useTheme.
        innerHTML: 'try{var t=localStorage.getItem("cafe-latte.theme");if(t==="light"||t==="dark")document.documentElement.dataset.theme=t}catch(e){}'
      }]
    }
  },
  css: ['~/assets/styles/main.scss'],
  appConfig: {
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
  // Serve font faces in the stylesheet. The inline font hook expects every head entry to be a string.
  features: { inlineStyles: false },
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
        'pdfmake/build/pdfmake.min', 'pdfmake/build/vfs_fonts', 'quill'
      ]
    }
  },
  primevue: {
    autoImport: false,
    options: {
      unstyled: true
    }
  },
  // The isolated dev workspace serves the original sources and their TypeScript project.
  typesDir: fileURLToPath(new URL('./.nuxt', import.meta.url))
})
