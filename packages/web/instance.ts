/** Format the effective lifetime in French for public notices and sign-in emails. */
export function durationLabel(value: number, unit: 'minute' | 'hour' | 'day') {
  return new Intl.NumberFormat('fr-FR', { style: 'unit', unit, unitDisplay: 'long' }).format(value)
}

/** Billing information safe to display before authentication. */
export interface PublicOffer {
  /** Whether this instance requires a recurring subscription. */
  mode: 'free' | 'revenuecat'
  /** Whether this offer can currently be used. */
  available: boolean
  /** Localized price including currency, when known. */
  amount: string | null
  /** Localized recurring interval, when known. */
  period: string | null
}

/** Public subset of the configuration shared by the legal pages and sign-in screen. */
export interface PublicInstance {
  /** Whether the instance has a signing secret and an available mail transport. */
  emailLogin: boolean
  /** Public challenge key when this notebook protects code requests. Older instances omit it. */
  turnstileSiteKey?: string | null
  /** Whether the operator has restricted account access to specific email addresses. */
  emailLoginRestricted: boolean
  /** Free access or currently configured hosted subscription. */
  offer: PublicOffer
  /** Annual agenda retention and upcoming summer reminder, when the server supports them. */
  annualReset?: { enabled: boolean, noticeDate: string | null }
  /** Who runs this instance, shown in the privacy policy and the terms of use. */
  operator: {
    name: string | null
    contact: string | null
  }
  /** Effective server lifetimes used in the public notices. */
  durations: {
    loginCodeMinutes: number
    loginRequestWindowMinutes: number
    webSessionHours: number
    rememberedWebSessionDays: number
    mobileSessionDays: number
    teacherPinMinutes: number
    unusedFileHours: number
  }
  /** Public hosting, email, processor and retention disclosures. */
  privacy: {
    /** Whether this notebook instance sends technical error reports. */
    diagnostics: boolean
    host: string | null
    mailProvider: string | null
    providers: string | null
    retention: string | null
  }
}

/** Duration offered on personal browsers, only when longer than a standard session. */
export function rememberedWebSessionDays(durations?: PublicInstance['durations']) {
  if (durations && durations.rememberedWebSessionDays * 24 > durations.webSessionHours)
    return durations.rememberedWebSessionDays
}
