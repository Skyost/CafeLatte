import { database } from '#platform'
/**
 * Store a nonempty attachment for the authenticated account and return its content digest.
 * The API middleware reads the raw bytes and enforces the size limit.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await requireSubscription(event, email)
  const bytes: Uint8Array<ArrayBuffer> = event.context.upload
  if (!bytes.length) {
    problem(400, 'Choisissez un fichier non vide.')
  }
  const db = await database(event),
    now = Date.now()
  await pruneLessonFiles(event, db, now, instanceConfig(event).durations.unusedFileHours, email)
  return { id: await storeLessonFile(event, db, email, bytes, now) }
})
