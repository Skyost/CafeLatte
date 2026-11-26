import { database } from '#platform'

export default defineEventHandler(async (event) => {
  if (getHeader(event, 'x-cafe-account')) await currentEmail(event)
  const token = tokenFor(event)
  if (token) await (await database(event)).batch([
    { sql: 'DELETE FROM teacher_challenges WHERE owner=?', args: [await digest('teacher-challenge:' + token)] },
    { sql: 'DELETE FROM sessions WHERE digest=?', args: [await digest(token)] }
  ])
  deleteCookie(event, cookieName, { path: '/' })
  return { ok: true }
})
