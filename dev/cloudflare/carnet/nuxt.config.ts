import { fileURLToPath } from 'node:url'

const localPath = (path: string) => fileURLToPath(new URL(path, import.meta.url))
const dev = process.env.NODE_ENV === 'development'

// Local Worker build: kept in dist/ so that `pnpm build` output stays untouched.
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
