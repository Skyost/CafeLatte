import { database } from '#platform'
import { rememberedWebSessionDays } from '@cafe-latte/web/instance'

/**
 * Consume the email challenge and create its session atomically. Browser
 * clients receive an HTTP-only cookie. A request with `client: 'mobile'`
 * receives the bearer token in the response alongside the notebook account ID.
 */
export default defineEventHandler(async (event) => {
  const body = event.context.input
  const email = normalizeEmail(body?.email)
  if (typeof body?.code !== 'string' || !/^\d{6}$/.test(body.code)) {
    problem(400, 'Saisissez les six chiffres du code.')
  }
  if (!emailAllowed(event, email)) {
    problem(401, 'Code incorrect ou expiré.')
  }
  const db = await database(event)
  const mac = await sign(event, email + ':' + body.code)
  const now = Date.now()
  const token = hex(crypto.getRandomValues(new Uint8Array(32)))
  const mobile = body.client === 'mobile'
  const durations = instanceConfig(event).durations
  const days = mobile ? durations.mobileSessionDays : body.rememberMe === true && rememberedWebSessionDays(durations)
  const maxAge = days ? days * 86400 : durations.webSessionHours * 3600
  const hash = await digest(token)
  const valid = 'FROM challenges WHERE email=? AND digest=? AND attempts<5 AND expires>?'
  await db.batch([
    { sql: 'INSERT INTO sessions(digest,email,expires) SELECT ?,email,? ' + valid, args: [hash, now + maxAge * 1000, email, mac, now] },
    { sql: 'DELETE ' + valid, args: [email, mac, now] }
  ])
  const [account] = await db.rows<{ id: string }>('SELECT a.id FROM sessions s JOIN notebook_accounts a USING(email) WHERE s.digest=?', hash)
  if (!account) {
    await db.run('UPDATE challenges SET attempts=attempts+1 WHERE email=? AND digest<>? AND attempts<5 AND expires>?', email, mac, now)
    problem(401, 'Code incorrect ou expiré.')
  }
  if (mobile) {
    return { email, token, accountId: account.id }
  }
  setCookie(event, cookieName, token, {
    httpOnly: true,
    secure: (publicOrigin(event) || getRequestURL(event).origin).startsWith('https:'),
    sameSite: 'lax',
    path: '/',
    maxAge
  })
  return { email, accountId: account.id }
})
