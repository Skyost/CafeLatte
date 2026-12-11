/**
 * Resolve a configured public base URL to its scheme, host and optional port.
 * Path, query and fragment are discarded. An unset or empty value returns an
 * empty prefix so links can stay relative on a shared host.
 *
 * @throws If the input is not an absolute HTTP(S) URL or contains credentials.
 * @example httpOrigin('https://carnet.example.org/carnet') // 'https://carnet.example.org'
 */
export function httpOrigin(value: string | undefined) {
  if (!value) {
    return ''
  }
  const url = new URL(value)
  if (!['http:', 'https:'].includes(url.protocol) || url.username || url.password) {
    throw new Error('Une origine publique doit être une URL HTTP ou HTTPS sans identifiants.')
  }
  return url.origin
}
