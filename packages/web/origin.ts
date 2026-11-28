/** Normalize a public HTTP origin used in browser links and social previews. */
export function httpOrigin(value: string | undefined) {
  if (!value) return ''
  const url = new URL(value)
  if (!['http:', 'https:'].includes(url.protocol) || url.username || url.password)
    throw new Error('Une origine publique doit être une URL HTTP ou HTTPS sans identifiants.')
  return url.origin
}
