/** Expand a short school UAI into a teacher portal address. */
export function schoolPortalInput(value: string) {
  const input = value.trim()
  return /^\d{7}[a-z]$/i.test(input)
    ? 'https://' + input.toLowerCase() + '.index-education.net/pronote/professeur.html'
    : input
}

/** Only PRONOTE servers belong here. ENT sign-in sites use a separate list. */
export function isPronoteHost(host: string, extraHosts = '') {
  if (!host) {
    return false
  }
  return host.endsWith('.index-education.net')
    || /^pronote\.\d{7}[a-z]\.ac-bordeaux\.fr$/.test(host)
    || /^portail\.(?:college|lycee)-[a-z0-9-]+\.ac-reunion\.fr$/.test(host)
    || extraHosts.split(',').some(extra => extra.trim().toLowerCase() === host)
}

/** Normalize a school address to its HTTPS teacher page or reject invalid input. */
export function teacherPortal(value: string) {
  const url = new URL(schoolPortalInput(value))
  if (url.protocol !== 'https:' || url.username || url.password || url.port || url.search || url.hash
    || !/^\/(?:[\w-]+\/)*(?:[\w-]+|(?:mobile\.)?professeur\.html)?$/.test(url.pathname)) {
    throw Error('Saisissez l’adresse HTTPS de l’Espace Professeurs de l’établissement.')
  }
  if (url.pathname === '/' && url.hostname.endsWith('.index-education.net')) {
    url.pathname = '/pronote/'
  }
  url.pathname = url.pathname.endsWith('/professeur.html') || url.pathname.endsWith('/mobile.professeur.html')
    ? url.pathname.replace(/\/mobile\.professeur\.html$/, '/professeur.html')
    : url.pathname.replace(/\/?$/, '/') + 'professeur.html'
  return url
}
