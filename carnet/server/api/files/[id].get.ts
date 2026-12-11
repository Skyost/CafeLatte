import { database } from '#platform'
/**
 * Read an attachment by its digest within the authenticated notebook. Request
 * `application/octet-stream` in Accept for raw bytes. Otherwise the response is
 * JSON with a base64 `bytes` field. Missing or inaccessible files return 404.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    id = getRouterParam(event, 'id')
  if (!id || !/^[a-f0-9]{64}$/.test(id)) {
    problem(404, 'Fichier introuvable.')
  }
  const bytes = await loadLessonFile(event, await database(event), email, id)
  if (!bytes) {
    problem(404, 'Ce fichier ne figure plus dans votre carnet.')
  }
  if (!getHeader(event, 'accept')?.includes('application/octet-stream')) {
    return { bytes: base64(bytes) }
  }
  setHeader(event, 'Content-Type', 'application/octet-stream')
  return bytes
})
