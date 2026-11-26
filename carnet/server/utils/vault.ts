import type { H3Event } from 'h3'

const encoder = new TextEncoder()
// Deriving and importing a key costs a digest and a WebCrypto import on every call.
const keys = new Map<string, Promise<CryptoKey>>()
function vaultKey(event: H3Event, purpose: string) {
  const material = purpose + '|' + secret(event)
  let key = keys.get(material)
  if (!key) {
    key = crypto.subtle
      .digest('SHA-256', encoder.encode(material))
      .then(hash => crypto.subtle.importKey('raw', hash, 'AES-GCM', false, ['encrypt', 'decrypt']))
    keys.set(material, key)
  }
  return key
}
/** Encrypt a provider credential for its owner with a purpose-specific key and fresh IV. */
export async function seal(event: H3Event, purpose: string, owner: string, value: string) {
  const iv = crypto.getRandomValues(new Uint8Array(12))
  const data = await crypto.subtle.encrypt(
    { name: 'AES-GCM', iv, additionalData: encoder.encode(owner) },
    await vaultKey(event, purpose),
    encoder.encode(value)
  )
  return base64(iv) + '.' + base64(new Uint8Array(data))
}
/** Authenticate and decrypt a stored credential for the same purpose and owner. */
export async function unseal(event: H3Event, purpose: string, owner: string, sealed: string) {
  const [iv, data] = sealed.split('.')
  const plain = await crypto.subtle.decrypt(
    { name: 'AES-GCM', iv: fromBase64(iv!), additionalData: encoder.encode(owner) },
    await vaultKey(event, purpose),
    fromBase64(data!)
  )
  return new TextDecoder().decode(plain)
}
