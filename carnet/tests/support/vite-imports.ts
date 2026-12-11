import { existsSync, readFileSync } from 'node:fs'
import type { LoadHook, ResolveHook } from 'node:module'
import { fileURLToPath } from 'node:url'

/** Node hooks that load browser modules written for Nuxt and Vite in tests. */
const root = new URL('../../', import.meta.url)
const aliases: Record<string, string> = { '~/': 'app/', '#shared/': 'shared/' }
const replacements: Record<string, string> = {
  'pdfmake/build/pdfmake.min': new URL('./pdfmake-recorder.ts', import.meta.url).href
}

/** Resolve Nuxt aliases, extensionless TypeScript imports and Vite asset queries. */
export const resolve: ResolveHook = async (specifier, context, next) => {
  if (replacements[specifier]) {
    return { url: replacements[specifier], shortCircuit: true }
  }
  const [path, query] = specifier.split('?') as [string, string | undefined]
  const alias = Object.keys(aliases).find(prefix => path.startsWith(prefix))
  let target = alias ? new URL(aliases[alias] + path.slice(alias.length), root).href : path
  if (/^(\.|file:)/.test(target) && !/\.\w+$/.test(target)) {
    const candidate = new URL(target + '.ts', context.parentURL)
    if (existsSync(fileURLToPath(candidate))) {
      target = candidate.href
    }
  }
  // Bundlers also accept extensionless paths into CommonJS packages.
  const resolved = await next(target, context).catch(() => next(target + '.js', context))
  return query ? { url: resolved.url + '?' + query, shortCircuit: true } : resolved
}

/** Serve `?raw` imports as text and `?inline` imports as data URLs, like Vite does. */
export const load: LoadHook = async (url, context, next) => {
  const query = new URL(url).search
  if (query !== '?raw' && query !== '?inline') {
    return next(url, context)
  }
  const file = readFileSync(fileURLToPath(url.split('?')[0]!))
  const value = query === '?raw' ? file.toString('utf8') : 'data:application/octet-stream;base64,' + file.toString('base64')
  return { format: 'module', source: 'export default ' + JSON.stringify(value), shortCircuit: true }
}
