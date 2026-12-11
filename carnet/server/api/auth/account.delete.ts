import { database, fileStore } from '#platform'
import { deleteDiscardedFiles } from '../../utils/file-retention'
import { eraseAccount } from '../../utils/account-deletion'

/**
 * Erase the authenticated notebook after the submitted confirmation matches its
 * email. The owner can still request deletion after their subscription expires.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  if (event.context.input?.confirmEmail !== email) {
    problem(400, 'Confirmez l’adresse du compte à supprimer.')
  }
  await eraseAccount(await database(event), email)
  forgetTeacherSessions(email)
  // The committed outbox survives an unavailable bucket or an interrupted request.
  const maintenance = { context: { ...event.context, notebookId: undefined } }
  await deleteDiscardedFiles(await database(maintenance), keys => fileStore(maintenance).delete(keys), 1000, await digest(email)).catch(() => {})
  deleteCookie(event, cookieName, { path: '/' })
  return { ok: true }
})
