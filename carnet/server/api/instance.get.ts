import { schoolYearSchedule } from '../utils/school-year'
import type { PublicInstance } from '@cafe-latte/web/instance'

/**
 * Expose the effective public configuration to the carnet and static vitrine.
 * This endpoint accepts cross-origin reads without authentication. Report mail
 * and billing availability while keeping recipient lists and credentials private.
 */
export default defineEventHandler(async (event) => {
  // The static website may run on a different origin. This response contains only public settings.
  setHeader(event, 'Access-Control-Allow-Origin', '*')
  const config = instanceConfig(event)
  const mailer = codeMailer(event)
  return {
    offer: await publicOffer(event),
    annualReset: schoolYearSchedule(Date.now(), config),
    durations: config.durations,
    operator: {
      name: config.operator.name.trim().slice(0, 200) || null,
      contact: publicContact(config.operator.contact)
    },
    privacy: {
      diagnostics: Boolean(config.sentryDsn),
      host: (event.context.cloudflare ? config.hosting.cloudflare : config.hosting.node) || null,
      mailProvider: mailer?.provider || null,
      providers: config.privacy.providers.trim() || null,
      retention: config.privacy.infrastructureRetention.trim() || null
    },
    turnstileSiteKey: config.turnstile.siteKey || null,
    emailLogin: Boolean(mailer && config.secret.length >= 32),
    emailLoginRestricted: config.access.allowedEmails.length > 0
  } satisfies PublicInstance
})

// An e-mail address or an HTTPS page where users can reach the operator.
function publicContact(value: string | undefined) {
  const contact = value?.trim() || ''
  if (/^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(contact) && contact.length <= 254) {
    return contact
  }
  try {
    const url = new URL(contact)
    return url.protocol === 'https:' && !url.username && !url.password ? url.href : null
  }
  catch {
    return null
  }
}
