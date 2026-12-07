import { fileStore } from '#platform'
import type { H3Event } from 'h3'
import type { Database } from './platform-types'

type Context = Pick<H3Event, 'context'>

/** Maximum unencoded attachment size accepted by the upload endpoints. */
export const lessonFileLimit = 8 * 1024 * 1024

/** Allow time for the client to save the item referencing an uploaded file. */
export async function pruneLessonFiles(event: Context, db: Database, now: number, unusedFileHours: number, email?: string) {
  const removed = await db.rows<{ object_key: string }>(
    `DELETE FROM lesson_files WHERE created<? ${email ? 'AND email=?' : ''} AND NOT EXISTS (
    SELECT 1 FROM items i, json_each(i.data,'$.attachments') a
    WHERE i.email=lesson_files.email AND i.deleted=0 AND json_extract(a.value,'$.fileId')=lesson_files.file_id) AND NOT EXISTS (
    SELECT 1 FROM items i, json_each(json_array(json_extract(i.data,'$.additionalContents'),json_extract(i.data,'$.assignments'))) lists, json_each(lists.value) b, json_each(b.value,'$.attachments') a
    WHERE i.email=lesson_files.email AND i.deleted=0 AND json_extract(a.value,'$.fileId')=lesson_files.file_id)
    RETURNING object_key`,
    now - unusedFileHours * 3_600_000,
    ...(email ? [email] : [])
  )
  // Each stored object has its own key, so a file uploaded again meanwhile keeps a different one.
  if (removed.length) await fileStore(event).delete(removed.map(row => row.object_key))
}

/**
 * Store the bytes under a fresh key, then record them. Two simultaneous uploads of one file keep the first record
 * and discard the other object, so pruning never removes an object that a record still references.
 */
export async function storeLessonFile(event: Context, db: Database, email: string, bytes: Uint8Array<ArrayBuffer>, now: number) {
  const id = hex(await crypto.subtle.digest('SHA-256', bytes))
  const known = await db.rows('UPDATE lesson_files SET created=? WHERE email=? AND file_id=? RETURNING file_id', now, email, id)
  if (known.length) return id
  // The account appears in object keys only as a digest.
  const key = (await digest(email)) + '/' + id + '/' + crypto.randomUUID()
  const store = fileStore(event)
  await store.put(key, bytes)
  const [kept] = await db.rows<{ object_key: string }>(
    `INSERT INTO lesson_files(email,file_id,object_key,size,created) VALUES(?,?,?,?,?)
    ON CONFLICT(email,file_id) DO UPDATE SET created=excluded.created RETURNING object_key`,
    email, id, key, bytes.length, now
  )
  if (kept?.object_key !== key) await store.delete([key])
  return id
}

/** Read an attachment of the account, or undefined when it is no longer stored. */
export async function loadLessonFile(event: Context, db: Database, email: string, id: string) {
  const [file] = await db.rows<{ object_key: string }>('SELECT object_key FROM lesson_files WHERE email=? AND file_id=?', email, id)
  return file && fileStore(event).get(file.object_key)
}

/** Whether every referenced attachment has already been uploaded by the account. */
export async function hasLessonFiles(db: Database, email: string, ids: string[]) {
  const found = await db.rows('SELECT file_id FROM lesson_files WHERE email=? AND file_id IN (SELECT value FROM json_each(?))', email, JSON.stringify(ids))
  return found.length === new Set(ids).size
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
