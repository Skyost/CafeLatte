/**
 * Use a separate local build directory for the static website while keeping the TypeScript
 * references on .nuxt.
 */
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
