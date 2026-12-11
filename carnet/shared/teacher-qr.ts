/** Pairing payload issued by the PRONOTE teacher portal. */
export interface TeacherQr {
  /** Teacher endpoint encoded in the QR. */
  url: string
  /** Opaque login value issued for pairing. */
  login: string
  /** Sensitive, short-lived pairing token. */
  jeton: string
}

/** Parse a pairing payload and verify that it targets an HTTPS teacher endpoint. */
export function teacherQr(value: unknown): TeacherQr {
  let data
  try {
    data = typeof value === 'string' && value.length < 12000 ? JSON.parse(value) : value
  }
  catch {
    /* Invalid QR */
  }
  if (
    !data
    || typeof data !== 'object'
    || typeof data.url !== 'string'
    || ![data.login, data.jeton].every(v => typeof v === 'string' && v.length > 0 && v.length <= 4096)
  ) {
    throw Error('Choisissez le QR d’ajout de compte généré dans votre Espace Professeurs.')
  }
  let url: URL
  try {
    url = new URL(data.url)
  }
  catch {
    throw Error('Adresse du QR PRONOTE invalide.')
  }
  if (
    url.protocol !== 'https:'
    || url.username
    || url.password
    || url.port
    || url.search
    || url.hash
    || !/^\/(?:[\w-]+\/)*(?:mobile\.)?professeur\.html$/.test(url.pathname)
  ) {
    throw Error('Un QR de l’Espace Professeurs est requis.')
  }
  return { url: url.href, login: data.login, jeton: data.jeton }
}
