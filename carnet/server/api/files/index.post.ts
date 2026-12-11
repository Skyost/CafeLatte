import { database } from '#platform'
/**
 * Store a nonempty attachment for the authenticated account and return its
 * content digest. Accept raw octets from the web or JSON with base64 `bytes`
 * from the companion. Both representations enforce the same decoded size limit.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await requireSubscription(event, email)
  let bytes: Uint8Array<ArrayBuffer> | undefined = event.context.upload
  if (!bytes) {
    const encoded = event.context.input?.bytes
    if (
      typeof encoded !== 'string'
      || encoded.length > 4 * Math.ceil(lessonFileLimit / 3)
      || !/^[A-Za-z0-9+/]+={0,2}$/.test(encoded)
    ) {
      problem(400, 'Choisissez un fichier de 8 Mo maximum.')
    }
    try {
      bytes = fromBase64(encoded)
    }
    catch {
      problem(400, 'Le fichier transmis est illisible.')
    }
  }
  if (!bytes.length) {
    problem(400, 'Choisissez un fichier non vide.')
  }
  if (bytes.length > lessonFileLimit) {
    problem(413, 'Le fichier dépasse 8 Mo.')
  }
  const db = await database(event),
    now = Date.now()
  await pruneLessonFiles(event, db, now, instanceConfig(event).durations.unusedFileHours, email)
  return { id: await storeLessonFile(event, db, email, bytes, now) }
})
