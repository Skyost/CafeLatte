import { calendarLimit } from '../../shared/calendar'

/**
 * Apply the origin and body-size checks shared by API writes. JSON payloads are
 * parsed into `event.context.input` and binary file uploads into `context.upload`.
 * File, archive and calendar upload requests are authenticated before buffering.
 */
export default defineEventHandler(async (event) => {
  if (!event.path.startsWith('/api/')) {
    return
  }
  setHeader(event, 'Cache-Control', 'no-store')
  if (['GET', 'HEAD', 'OPTIONS'].includes(event.method)) {
    return
  }
  const origin = getHeader(event, 'origin')
  if (
    getHeader(event, 'sec-fetch-site') === 'cross-site'
    || (origin && origin !== (publicOrigin(event) || getRequestURL(event).origin))
  ) {
    problem(403, 'Origine de la requête refusée.')
  }
  const path = event.path.split('?')[0]
  const type = getHeader(event, 'content-type') || ''
  // Large bodies are read only for a signed-in account.
  const upload = event.method === 'POST' && path === '/api/files'
  const calendar = event.method === 'POST' && path === '/api/items/import'
  const restore = event.method === 'POST' && path === '/api/items/restore'
  if (upload || calendar || restore) {
    await currentEmail(event)
  }
  const declared = Number(getHeader(event, 'content-length'))
  if (upload) {
    if (!type.startsWith('application/octet-stream')) {
      problem(415, 'Un fichier binaire est requis.')
    }
    if (declared > lessonFileLimit) {
      problem(413, 'Le fichier dépasse 8 Mo.')
    }
    event.context.upload = await limitedBytes(getRequestWebStream(event), lessonFileLimit)
    return
  }
  if (!type.startsWith('application/json')) {
    problem(415, 'Un corps JSON est requis.')
  }
  // JSON escaping can double the size of a calendar's line breaks.
  const limit = calendar ? 2 * calendarLimit + 1024 : restore ? 320 * 1024 : 96 * 1024
  if (declared > limit) {
    problem(413, 'Le contenu est trop volumineux.')
  }
  // Nitro’s Worker adapter forwards bodies only for POST, PUT and PATCH. For DELETE the
  // original Request still owns the stream, and the emulated Node stream never ends.
  const workerRequest: Request | undefined = event.method === 'DELETE' ? event.context.cloudflare?.request : undefined
  const raw = await limitedText(workerRequest && !workerRequest.bodyUsed ? workerRequest.body : getRequestWebStream(event), limit)
  try {
    event.context.input = raw ? JSON.parse(raw) : {}
  }
  catch {
    problem(400, 'Contenu JSON invalide.')
  }
})
