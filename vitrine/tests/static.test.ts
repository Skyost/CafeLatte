import assert from 'node:assert/strict'
import { existsSync, readFileSync } from 'node:fs'
import { test } from 'node:test'

const output = new URL('../.output/', import.meta.url)
function artifact(path: string) {
  return readFileSync(new URL('public/' + path, output), 'utf8')
}

test('les trois pages de la vitrine se lisent sur un simple serveur de fichiers', () => {
  const routes = ['', 'tarifs', 'faq']
  // A production domain is required for absolute sitemap entries; an offline preview can omit it.
  if (artifact('index.html').includes('rel="canonical"')) {
    const urls = [...artifact('sitemap.xml').matchAll(/<loc>([^<]+)<\/loc>/g)]
      .map(match => new URL(match[1]!).pathname.replace(/\/$/, ''))
    assert.deepEqual(urls.sort(), routes.map(route => route && '/' + route).sort())
  }
  for (const route of routes) {
    const html = artifact((route && route + '/') + 'index.html')
    assert.match(html, /<h1\b[^>]*>[^<]+<\/h1>/)
    assert.match(html, /property="og:image"/)
    assert.match(html, /<a\b[^>]*href="[^"]*\/inscription"[^>]*>(?:<!--.*?-->)*\s*Créer mon carnet/)
    assert.ok(html.includes('href="/favicon.svg"'))
    assert.ok(html.includes('href="/favicon.ico"'))
  }
  assert.deepEqual(
    readFileSync(new URL('public/favicon.ico', output)),
    readFileSync(new URL('../../packages/web/public/favicon.ico', import.meta.url))
  )
  for (const name of ['logo.svg', 'logo-reversed.svg', 'icon.svg']) {
    assert.deepEqual(readFileSync(new URL('public/brand/' + name, output)),
      readFileSync(new URL('../../packages/shared/assets/brand/' + name, import.meta.url)))
  }
  for (const path of ['server/', 'public/api/', 'public/carnet/', 'public/connexion/', 'public/inscription/']) {
    assert.equal(existsSync(new URL(path, output)), false, path)
  }
})

test('les questions et leurs réponses sont présentes dans le HTML statique de la FAQ', () => {
  const html = artifact('faq/index.html')
  const panel = html.match(/<article\b[^>]*id="code"[^>]*>([\s\S]*?)<\/article>/)?.[1]
  assert.ok(panel)
  const answer = panel.match(/aria-controls="([^"]+)"/)?.[1]
  assert.ok(answer && panel.includes('id="' + answer + '"'))
  assert.ok(panel.includes('Un nouveau code peut être demandé'))
})

test('les mentions légales appartiennent au carnet et les anciennes adresses restent accessibles', () => {
  const home = artifact('index.html')
  const site = home.match(/<link rel="canonical" href="([^"]+)"/)?.[1]
  const carnet = home.match(/href="([^"]*)\/connexion"/)?.[1]
  assert.notEqual(carnet, undefined)
  for (const path of ['/confidentialite', '/conditions']) {
    const target = carnet + path
    assert.ok(home.includes('href="' + target + '"'))
    const file = path.slice(1) + '/index.html'
    if (carnet && (!site || carnet !== new URL(site).origin)) {
      const redirect = artifact(file)
      assert.ok(redirect.includes('<link rel="canonical" href="' + target + '">'))
      assert.ok(redirect.includes('http-equiv="refresh" content="0;url=' + target + '"'))
    }
    else {
      assert.equal(existsSync(new URL('public/' + file, output)), false)
    }
  }
})
