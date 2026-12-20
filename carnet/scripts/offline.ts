import { readdir, readFile, writeFile } from 'node:fs/promises'
import { join } from 'node:path'
import { logo } from '@cafe-latte/shared/brand'

/** Package only the anonymous application, including lazy chunks (ProseMirror, PDF, iCal) and fonts. */
export async function buildOfflineWorker(publicDir: string) {
  const client = join(publicDir, '_nuxt')
  const { id } = JSON.parse(await readFile(join(client, 'builds/latest.json'), 'utf8'))
  const assets = (await readdir(client)).filter(file => /\.(js|css|woff2)$/.test(file)).map(file => '/_nuxt/' + file)
  assets.push('/_nuxt/builds/meta/' + id + '.json', logo.icon, logo.light, logo.dark)
  const worker = await readFile(new URL('./offline-worker.js', import.meta.url), 'utf8')
  await writeFile(join(publicDir, 'carnet-offline.js'), 'self.notebookRelease = ' + JSON.stringify({ id, assets }) + '\n' + worker)
}
