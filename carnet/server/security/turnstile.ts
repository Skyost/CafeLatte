type TurnstileKeys = { siteKey: string, secretKey: string }
const unavailable = { status: 503, message: 'La vérification anti-robot est momentanément indisponible. Réessayez dans un instant.' }

/** Reject unverified requests before opening the database or updating the email/IP counters. */
export async function checkLoginChallenge(keys: TurnstileKeys, token: unknown, hostname: string, request: typeof fetch = fetch) {
  if (!keys.siteKey && !keys.secretKey) {
    return
  }
  if (!keys.siteKey || !keys.secretKey) {
    return unavailable
  }
  if (typeof token !== 'string' || !token.trim() || token.length > 2048) {
    return { status: 428, message: 'Effectuez la vérification anti-robot pour recevoir votre code.' }
  }
  try {
    const response = await request('https://challenges.cloudflare.com/turnstile/v0/siteverify', {
      method: 'POST',
      body: new URLSearchParams({ secret: keys.secretKey, response: token }),
      signal: AbortSignal.timeout(8000)
    })
    if (!response.ok) {
      return unavailable
    }
    const result = await response.json() as { 'success'?: boolean, 'hostname'?: string, 'action'?: string, 'error-codes'?: string[] }
    if (result['error-codes']?.some(code => ['internal-error', 'invalid-input-secret', 'missing-input-secret'].includes(code))) {
      return unavailable
    }
    if (result.success !== true || result.action !== 'login_code' || result.hostname !== hostname) {
      return { status: 403, message: 'La vérification anti-robot a expiré ou a échoué. Recommencez pour recevoir votre code.' }
    }
  }
  catch { return unavailable }
}
