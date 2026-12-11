import type { H3Event } from 'h3'
import { database } from '#platform'
import { accountEmail } from '../email/address'

/**
 * Browser session cookie shared by verification, session lookup, sign-out and deletion. The mobile
 * app uses a bearer token.
 */
export const cookieName = 'cafe_session'
const encoder = new TextEncoder()
/** Raise an HTTP error with a message consumable by both notebook clients. */
export function problem(statusCode: number, message: string): never {
  throw createError({
    statusCode,
    message,
    data: {
      message
    }
  })
}
/** Validate and canonicalize the account identifier before lookup or delivery. */
export function normalizeEmail(value: unknown) {
  return accountEmail(value) ?? problem(400, 'Vérifiez votre adresse e-mail.')
}
/** Check a canonical account address against the current instance policy. */
export function emailAllowed(event: H3Event, email: string) {
  const { allowedEmails } = instanceConfig(event).access
  return !allowedEmails.length || allowedEmails.includes(email)
}
/** CAFELATTE_PUBLIC_ORIGIN may be written with a trailing slash or a path. Only its origin is compared and reused. */
export function publicOrigin(event: H3Event) {
  const configured = instanceConfig(event).url
  if (!configured || !URL.canParse(configured)) {
    return undefined
  }
  const url = new URL(configured)
  return url.protocol === 'https:' || url.protocol === 'http:' ? url.origin : undefined
}
/** Read the persistent instance secret or report an unconfigured server. */
export function secret(event: H3Event) {
  const key = instanceConfig(event).secret
  if (!key || key.length < 32) {
    problem(503, 'La clé secrète du serveur reste à configurer.')
  }
  return key
}
/** Encode bytes in lowercase hexadecimal for database keys and bearer tokens. */
export function hex(bytes: ArrayBuffer | Uint8Array) {
  return Array.from(new Uint8Array(bytes), x => x.toString(16).padStart(2, '0')).join('')
}
/** Hash a credential before looking it up in storage. */
export async function digest(input: string) {
  return hex(await crypto.subtle.digest('SHA-256', encoder.encode(input)))
}
// Rate limits sign on every request. Import the HMAC key once per instance secret.
let signingKey: { secret: string, key: Promise<CryptoKey> } | undefined
/** Compute an instance-keyed HMAC used by challenges and rate-limit keys. */
export async function sign(event: H3Event, text: string) {
  const current = secret(event)
  if (signingKey?.secret !== current) {
    signingKey = {
      secret: current,
      key: crypto.subtle.importKey('raw', encoder.encode(current), { name: 'HMAC', hash: 'SHA-256' }, false, [
        'sign'
      ])
    }
  }
  return hex(await crypto.subtle.sign('HMAC', await signingKey.key, encoder.encode(text)))
}
/** Read a mobile bearer token or the web session cookie. */
export function tokenFor(event: H3Event) {
  return (
    getHeader(event, 'authorization')?.match(/^Bearer ([0-9a-f]{64})$/)?.[1]
    || getCookie(event, cookieName)
    || ''
  )
}
/** Resolve a live session and detect requests sent from a tab belonging to another account. */
export async function currentEmail(event: H3Event) {
  const token = tokenFor(event)
  if (!token || token.length !== 64) {
    problem(401, 'Connectez-vous pour ouvrir votre espace.')
  }
  const db = await database(event)
  const hash = await digest(token)
  const [session] = await db.rows<{ email: string, id: string }>(
    'SELECT s.email,a.id FROM sessions s JOIN notebook_accounts a ON a.email=s.email WHERE s.digest=? AND s.expires>?',
    hash,
    Date.now()
  )
  if (!session) {
    if ((await db.rows('SELECT 1 FROM erased_sessions WHERE digest=? AND expires>?', hash, Date.now())).length) {
      throw createError({ statusCode: 410, data: { code: 'account_deleted', message: 'Ce compte a été supprimé.' } })
    }
    problem(401, 'Votre session a expiré. Demandez un nouveau code.')
  }
  if (!emailAllowed(event, session.email)) {
    problem(401, 'Votre adresse n’a plus accès à ce serveur.')
  }
  const expected = getHeader(event, 'x-cafe-account')
  if (expected && expected !== session.email) {
    problem(401, 'Le compte ouvert dans ce navigateur a changé. Rouvrez le carnet.')
  }
  event.context.notebookId = session.id
  return session.email
}
/** Atomically count attempts in a fixed window and reject requests above the allowance. */
export async function limit(event: H3Event, subject: string, max: number, period: number) {
  const now = Date.now()
  const db = await database(event)
  const key = await sign(event, 'rate:' + subject)
  const rows = await db.rows(
    'INSERT INTO throttles(key,hits,expires) VALUES(?,1,?) ON CONFLICT(key) DO UPDATE SET hits=CASE WHEN expires<=? THEN 1 ELSE hits+1 END, expires=CASE WHEN expires<=? THEN excluded.expires ELSE expires END WHERE hits<? OR expires<=? RETURNING hits',
    key,
    now + period,
    now,
    now,
    max,
    now
  )
  if (!rows.length) {
    problem(429, 'Trop de demandes. Réessayez plus tard.')
  }
}
