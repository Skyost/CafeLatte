import type { H3Event } from 'h3'
import type { FileStore } from '../utils/platform-types'

interface R2Bucket {
  put(key: string, value: Uint8Array): Promise<unknown>
  get(key: string): Promise<{ arrayBuffer(): Promise<ArrayBuffer> } | null>
  delete(keys: string | string[]): Promise<void>
}

/** Adapt the R2 bucket bound as FILES. Uploads fail clearly when the deployment has none. */
export function fileStore(event: Pick<H3Event, 'context'>): FileStore {
  const bucket = event.context.cloudflare?.env?.FILES as R2Bucket | undefined
  if (!bucket) {
    throw createError({ statusCode: 503, statusMessage: 'File storage unavailable' })
  }
  return {
    async put(key, bytes) {
      await bucket.put(key, bytes)
    },
    async get(key) {
      const object = await bucket.get(key)
      return object ? new Uint8Array(await object.arrayBuffer()) : undefined
    },
    async delete(keys) {
      // R2 removes at most 1000 keys per call.
      for (let i = 0; i < keys.length; i += 1000) {
        await bucket.delete(keys.slice(i, i + 1000))
      }
    }
  }
}
