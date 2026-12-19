import { database } from '#platform'

export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  const id = event.context.input?.id
  if (typeof id !== 'string' || !/^[a-f0-9]{32}$/.test(id)) {
    problem(400, 'Lien de calendrier invalide.')
  }
  const rows = await (await database(event)).rows(
    'UPDATE notebook_accounts SET calendar_id=NULL,calendar_kinds=NULL WHERE email=? AND id=? AND calendar_id=? RETURNING id',
    email, event.context.notebookId, id)
  if (!rows.length) {
    problem(409, 'Le lien a changé. Actualisez la page avant de réessayer.')
  }
  return calendarSettings(event, { calendar_id: null, calendar_kinds: null })
})
