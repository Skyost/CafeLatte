/** Serve the advertised Bing photo if a classroom browser cannot load it from the provider. */
export default defineEventHandler(async (event) => {
  const id = getQuery(event).id
  if (typeof id !== 'string' || !id) {
    throw createError({ statusCode: 400 })
  }
  const photo = await $fetch('/api/backgrounds/bing')
  const url = new URL(photo.url)
  // Only serve the image in the validated daily feed, keeping its URL and credit in sync.
  if (url.searchParams.get('id') !== id) {
    throw createError({ statusCode: 404 })
  }
  try {
    const response = await fetch(url, { signal: AbortSignal.timeout(8000), redirect: 'error' })
    if (!response.ok || response.headers.get('content-type')?.split(';')[0] !== 'image/jpeg') {
      throw Error()
    }
    const bytes = await limitedBytes(response.body, 8_000_000)
    setHeader(event, 'Content-Type', 'image/jpeg')
    setHeader(event, 'Cache-Control', 'public, max-age=86400')
    return bytes
  }
  catch {
    throw createError({ statusCode: 503, statusMessage: 'Image Bing indisponible' })
  }
})
