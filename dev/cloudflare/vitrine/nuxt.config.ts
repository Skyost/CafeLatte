// Keep local Cloudflare builds separate from both normal development and publishable HTML.
export default defineNuxtConfig({
  buildDir: '.cloudflare/nuxt',
  nitro: {
    output: {
      dir: '.cloudflare/output'
    }
  },
  vite: {
    optimizeDeps: {
      include: ['@lucide/vue']
    }
  },
  // The website's TypeScript project references .nuxt in both development modes.
  typesDir: '.nuxt'
})
