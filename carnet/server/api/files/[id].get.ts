import { database } from '#platform'
// The web client asks for the raw file. The mobile app reads it as base64 JSON.
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    id = getRouterParam(event, 'id')
  if (!id || !/^[a-f0-9]{64}$/.test(id)) problem(404, 'Fichier introuvable.')
  const bytes = await loadLessonFile(event, await database(event), email, id)
  if (!bytes) problem(404, 'Ce fichier ne figure plus dans votre carnet.')
  if (!getHeader(event, 'accept')?.includes('application/octet-stream')) return { bytes: base64(bytes) }
  setHeader(event, 'Content-Type', 'application/octet-stream')
  return bytes
})
