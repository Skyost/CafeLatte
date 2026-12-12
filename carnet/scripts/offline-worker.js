// Nitro supplies the release id and the allowlist of public files before this script.
const prefix = 'cafe-latte-shell-'
const name = prefix + self.notebookRelease.id
const assets = new Set(self.notebookRelease.assets)
const shell = '/carnet'

self.addEventListener('install', (event) => {
  // A partial download must never replace a working release. The SPA shell carries no session.
  event.waitUntil(caches.open(name).then(cache => cache.addAll(
    [shell, ...assets].map(path => new Request(path, { credentials: 'omit', redirect: 'error' }))
  )))
})

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(prefix) && key !== name) {
        await caches.delete(key)
      }
    }
    await self.clients.claim()
  })())
})

self.addEventListener('fetch', (event) => {
  const request = event.request
  const url = new URL(request.url)
  if (request.method !== 'GET' || url.origin !== self.location.origin) {
    return
  }
  if (assets.has(url.pathname) && !url.search) {
    event.respondWith(caches.match(request, { cacheName: name }).then(hit => hit || fetch(request)))
    return
  }
  // Online navigation discovers new releases. API calls, including sign-in and files, never enter this cache.
  if (request.mode === 'navigate' && (url.pathname === shell || url.pathname.startsWith(shell + '/') || url.pathname === '/connexion' || url.pathname === '/')) {
    event.respondWith(fetch(request).catch(async (error) => {
      if (url.pathname === '/') {
        return Response.redirect(new URL(shell, url))
      }
      const cached = await caches.match(shell, { cacheName: name })
      if (!cached) {
        throw error
      }
      return cached
    }))
  }
})
