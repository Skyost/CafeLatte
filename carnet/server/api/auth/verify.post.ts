import { database } from '#platform'
import { rememberedWebSessionDays } from '@cafe-latte/web/instance'

export default defineEventHandler(async (event) => {
  const body = event.context.input
  const email = normalizeEmail(body?.email)
  if (typeof body?.code !== 'string' || !/^\d{6}$/.test(body.code))
    problem(400, 'Saisissez les six chiffres du code.')
  if (!emailAllowed(event, email)) problem(401, 'Code incorrect ou expiré.')
  const db = await database(event)
  const mac = await sign(event, email + ':' + body.code)
  const now = Date.now()
  const used = await db.rows(
    'DELETE FROM challenges WHERE email=? AND digest=? AND attempts<5 AND expires>? RETURNING email',
    email,
    mac,
    now
  )
  if (!used.length) {
    await db.run(
      'UPDATE challenges SET attempts=attempts+1 WHERE email=? AND digest<>? AND attempts<5 AND expires>?',
      email,
      mac,
      now
    )
    problem(401, 'Code incorrect ou expiré.')
  }
  const token = hex(crypto.getRandomValues(new Uint8Array(32)))
  const mobile = body.client === 'mobile'
  const durations = instanceConfig(event).durations
  const days = mobile ? durations.mobileSessionDays : body.rememberMe === true && rememberedWebSessionDays(durations)
  const maxAge = days ? days * 86400 : durations.webSessionHours * 3600
  await db.run(
    'INSERT INTO sessions(digest,email,expires) VALUES(?,?,?)',
    await digest(token),
    email,
    now + maxAge * 1000
  )
  if (mobile) return { email, token }
  setCookie(event, cookieName, token, {
    httpOnly: true,
    secure: (publicOrigin(event) || getRequestURL(event).origin).startsWith('https:'),
    sameSite: 'lax',
    path: '/',
    maxAge
  })
  return { email }
})
