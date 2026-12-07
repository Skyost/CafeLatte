import { fileURLToPath } from 'node:url'

const localPath = (path: string) => fileURLToPath(new URL(path, import.meta.url))
const dev = process.env.NODE_ENV === 'development'

/**
 * Build the local Worker into dist and use a persisted local binding adapter in development. Normal
 * notebook build output is kept separate.
 */
export default defineNuxtConfig({
  buildDir: '.cloudflare/nuxt',
  nitro: {
    preset: 'cloudflare-module',
    output: { dir: 'dist' },
    ...(dev && {
      alias: { '#platform': localPath('../../../carnet/server/adapters/cloudflare-dev.ts') },
      cloudflare: {
        dev: {
          configPath: localPath('../carnet.jsonc'),
          persistDir: localPath('../../../.cloudflare/state/v3')
        }
      }
    })
  }
})
