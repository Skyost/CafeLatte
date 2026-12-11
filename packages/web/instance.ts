/**
 * Write a configured lifetime in French for policies and sign-in messages.
 * @param value - Count expressed in the supplied unit.
 * @param unit - Unit to pluralize. The formatter does not convert the count.
 * @example durationLabel(2, 'day') // "2 jours"
 */
export function durationLabel(value: number, unit: 'minute' | 'hour' | 'day') {
  return new Intl.NumberFormat('fr-FR', { style: 'unit', unit, unitDisplay: 'long' }).format(value)
}

/** Recurring RevenueCat package selected at checkout. */
export type BillingCycle = 'monthly' | 'annual'

/**
 * Price advertised by this instance before sign-in. The checkout confirms the
 * store price. A teacher’s entitlement or billing exemption is account-specific
 * and is read through the authenticated billing endpoint.
 */
export interface PublicOffer {
  /** Whether this instance requires a recurring subscription. */
  mode: 'free' | 'revenuecat'
  /**
   * True for free instances or when the server has a usable billing configuration.
   * Email sign-in is checked independently through `PublicInstance.emailLogin`.
   */
  available: boolean
  /** Localized price including currency, when known. */
  amount: string | null
  /** Localized recurring interval, when known. */
  period: string | null
  /** Full annual web price. Omitted on monthly-only, free and older instances. */
  annualAmount?: string
}

const currencySymbols: Record<string, string> = { '€': 'EUR', '£': 'GBP' }

/** Read one advertised price with an explicit currency and an unambiguous decimal amount. */
function readOfferPrice(label?: string | null) {
  // French displays group thousands with spaces. Accept ungrouped decimal points as well.
  const parts = label?.trim().match(/^(?:(€|£|[A-Z]{3})\s*)?(\d{1,3}(?:[ \u00a0\u202f]\d{3})+|\d+)(?:[,.](\d+))?\s*(€|£|[A-Z]{3})?$/u)
  if (!parts || !!parts[1] === !!parts[4]) {
    return
  }
  const unit = parts[1] || parts[4]!
  const currency = currencySymbols[unit] ?? unit
  if (!Intl.supportedValuesOf('currency').includes(currency)) {
    return
  }
  const format = new Intl.NumberFormat('fr-FR', { style: 'currency', currency })
  const decimals = format.resolvedOptions().maximumFractionDigits ?? 2
  const fraction = parts[3] ?? ''
  if (fraction.length > decimals) {
    return
  }
  const minorUnits = Number(parts[2]!.replace(/\s/g, '') + fraction.padEnd(decimals, '0'))
  if (!Number.isSafeInteger(minorUnits)) {
    return
  }
  return { currency, minorUnits, decimals, format }
}

/** Display values derived from the advertised annual price in its own currency. */
export interface AnnualOfferQuote {
  /** A twelfth of the annual charge, rounded to the nearest minor currency unit. */
  monthlyEquivalent: string
  /** Saving over twelve separate monthly payments, when both prices are comparable. */
  saved?: string
}

/** Show the annual plan’s monthly equivalent even if the instance has no comparable monthly price. */
export function annualOfferQuote(offer?: PublicOffer): AnnualOfferQuote | undefined {
  if (offer?.mode !== 'revenuecat' || !offer.available) {
    return
  }
  const annual = readOfferPrice(offer.annualAmount)
  if (!annual) {
    return
  }
  const divisor = 10 ** annual.decimals
  const quote: AnnualOfferQuote = {
    monthlyEquivalent: annual.format.format(Math.round(annual.minorUnits / 12) / divisor)
  }
  const monthly = readOfferPrice(offer.amount)
  if (monthly && monthly.currency === annual.currency) {
    const fullYear = 12 * monthly.minorUnits
    if (Number.isSafeInteger(fullYear) && fullYear > annual.minorUnits) {
      quote.saved = annual.format.format((fullYear - annual.minorUnits) / divisor)
    }
  }
  return quote
}

/**
 * Response of the public `GET /api/instance` endpoint. The static website
 * can fetch it across origins without a session. Policy pages use the same
 * effective settings as the sign-in flow and the server cleanup tasks.
 */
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
  annualReset?: {
    /** Whether the server performs the annual agenda cleanup. */
    enabled: boolean
    /**
     * Cutoff date (YYYY-MM-DD) in the school timezone. From June 1 until August 30 it identifies
     * the upcoming reset. Null outside the notice period or when disabled.
     */
    noticeDate: string | null
  }
  /** Who runs this instance, shown in the privacy policy and the terms of use. */
  operator: {
    /** Public operator name configured for legal notices, or null when omitted. */
    name: string | null
    /** Validated email address or HTTPS contact page, or null when unavailable. */
    contact: string | null
  }
  /** Effective server lifetimes used in the public notices. */
  durations: {
    /** Lifetime of an emailed code from issue to expiry. */
    loginCodeMinutes: number
    /** Time window over which repeated code requests count towards the limit. */
    loginRequestWindowMinutes: number
    /** Lifetime of a standard browser session after verification. */
    webSessionHours: number
    /** Lifetime offered when the user explicitly remembers this browser. Zero disables the option. */
    rememberedWebSessionDays: number
    /** Lifetime of the bearer token issued to the companion after verification. */
    mobileSessionDays: number
    /** Time allowed to finish a pending PRONOTE verification challenge. */
    teacherPinMinutes: number
    /** Minimum age at which an unreferenced notebook file becomes eligible for cleanup. */
    unusedFileHours: number
  }
  /** Public hosting, email, processor and retention disclosures. */
  privacy: {
    /** Whether this notebook instance sends technical error reports. */
    diagnostics: boolean
    /** Public hosting provider for the active adapter, or null when undisclosed. */
    host: string | null
    /** Name reported by the selected mail transport, or null when unavailable. */
    mailProvider: string | null
    /** Additional processors or hosting locations disclosed by the operator. */
    providers: string | null
    /** Operator-provided information about retention of infrastructure logs and backups. */
    retention: string | null
  }
}

/**
 * Decide whether to offer “remember this browser” on the sign-in form.
 * @returns The configured number of days only if it extends the standard session.
 * Missing settings, zero, and an equal or shorter lifetime return undefined.
 */
export function rememberedWebSessionDays(durations?: PublicInstance['durations']) {
  if (durations && durations.rememberedWebSessionDays * 24 > durations.webSessionHours) {
    return durations.rememberedWebSessionDays
  }
}
