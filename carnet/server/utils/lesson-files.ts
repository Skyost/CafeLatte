import type { Database } from './platform-types'

/** Maximum unencoded attachment size accepted by the upload endpoints. */
export const lessonFileLimit = 8 * 1024 * 1024

/** Allow time for the client to save the item referencing an uploaded file. */
export async function pruneLessonFiles(db: Database, now: number, unusedFileHours: number, email?: string) {
  await db.run(
    `DELETE FROM lesson_file_parts WHERE created<? ${email ? 'AND email=?' : ''} AND NOT EXISTS (
    SELECT 1 FROM items i, json_each(i.data,'$.attachments') a
    WHERE i.email=lesson_file_parts.email AND i.deleted=0 AND json_extract(a.value,'$.fileId')=lesson_file_parts.file_id) AND NOT EXISTS (
    SELECT 1 FROM items i, json_each(json_array(json_extract(i.data,'$.additionalContents'),json_extract(i.data,'$.assignments'))) lists, json_each(lists.value) b, json_each(b.value,'$.attachments') a
    WHERE i.email=lesson_file_parts.email AND i.deleted=0 AND json_extract(a.value,'$.fileId')=lesson_file_parts.file_id)`,
    now - unusedFileHours * 3_600_000,
    ...(email ? [email] : [])
  )
}

/** Files are stored as base64 text in 256 kB parts, which also fit in a D1 row. */
export async function storeLessonFile(db: Database, email: string, bytes: Uint8Array<ArrayBuffer>, now: number) {
  const id = hex(await crypto.subtle.digest('SHA-256', bytes))
  const encoded = base64(bytes)
  const chunk = 256 * 1024
  await db.batch(
    Array.from({ length: Math.ceil(encoded.length / chunk) }, (_, index) => ({
      sql: 'INSERT INTO lesson_file_parts(email,file_id,part,value,created) VALUES(?,?,?,?,?) ON CONFLICT(email,file_id,part) DO UPDATE SET created=excluded.created',
      args: [email, id, index, encoded.slice(index * chunk, (index + 1) * chunk), now]
    }))
  )
  return id
}

/** Encode binary attachments in chunks small enough for the JavaScript argument limit. */
export function base64(bytes: Uint8Array) {
  let binary = ''
  // Spreading a large array into String.fromCharCode overflows the call stack.
  for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000))
  return btoa(binary)
}
/** Decode stored or uploaded attachment data to bytes. */
export function fromBase64(text: string) {
  return Uint8Array.from(atob(text), c => c.charCodeAt(0))
}
