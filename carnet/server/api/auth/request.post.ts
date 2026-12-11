import { checkLoginChallenge } from '../../security/turnstile'
import { clientAddress, database } from '#platform'

/**
 * Request a single-use sign-in code subject to the instance access policy and
 * request limits. A successful response also covers an excluded address or
 * a suppressed repeat request. It does not confirm delivery.
 */
export default defineEventHandler(async (event) => {
  const email = normalizeEmail(event.context.input?.email)
  const mailer = codeMailer(event)
  if (!mailer) {
    problem(503, 'L’envoi des codes reste à configurer sur ce serveur.')
  }
  const config = instanceConfig(event)
  const check = await checkLoginChallenge(config.turnstile, event.context.input?.challengeToken, new URL(publicOrigin(event) || getRequestURL(event).origin).hostname)
  if (check) {
    problem(check.status, check.message)
  }
  const db = await database(event)
  const now = Date.now()
  const { loginCodeMinutes, loginRequestWindowMinutes } = config.durations
  const windowMs = loginRequestWindowMinutes * 60_000
  await limit(event, 'ip:' + clientAddress(event), 30, windowMs)
  await limit(event, 'mail:' + email, 6, windowMs)
  // A code request must not disclose whether the address is on the instance's list.
  if (!emailAllowed(event, email)) {
    return { ok: true }
  }
  // Use rejection sampling to keep all six-digit codes equally likely.
  const sample = new Uint32Array(1)
  do {
    crypto.getRandomValues(sample)
  } while (sample[0]! >= 4_294_000_000)
  const code = String(sample[0]! % 1_000_000).padStart(6, '0')
  const mac = await sign(event, email + ':' + code)
  const rows = await db.rows(
    'INSERT INTO challenges(email,digest,issued,expires) VALUES(?,?,?,?) ON CONFLICT(email) DO UPDATE SET digest=excluded.digest,issued=excluded.issued,expires=excluded.expires,attempts=0 WHERE issued<=? RETURNING email',
    email,
    mac,
    now,
    now + loginCodeMinutes * 60_000,
    now - 60_000
  )
  if (!rows.length) {
    return { ok: true }
  }
  try {
    await mailer.send({ to: email, code, minutes: loginCodeMinutes })
  }
  catch {
    await db.run('DELETE FROM challenges WHERE email=? AND digest=?', email, mac)
    problem(503, 'L’envoi du code a échoué. Réessayez dans quelques minutes.')
  }
  return { ok: true }
})
