import { database } from '#platform'
// The web client asks for the raw file. The mobile app reads it as base64 JSON.
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    id = getRouterParam(event, 'id')
  if (!id || !/^[a-f0-9]{64}$/.test(id)) problem(404, 'Fichier introuvable.')
  const db = await database(event),
    parts = await db.rows<{ value: string }>(
      'SELECT value FROM lesson_file_parts WHERE email=? AND file_id=? ORDER BY part',
      email,
      id
    )
  if (!parts.length) problem(404, 'Ce fichier ne figure plus dans votre carnet.')
  const bytes = parts.map(p => p.value).join('')
  if (!getHeader(event, 'accept')?.includes('application/octet-stream')) return { bytes }
  setHeader(event, 'Content-Type', 'application/octet-stream')
  return fromBase64(bytes)
})
