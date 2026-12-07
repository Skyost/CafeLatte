import { defineCafeLatteConfig } from './server/config.ts'

/**
 * Self-hosted instance overrides. The exported loader combines these values
 * with CAFELATTE_ environment settings and built-in defaults for each runtime.
 * Keep optional overrides omitted to use the deployment environment.
 */
export default defineCafeLatteConfig({
  // Keep previous years in the agenda by setting CAFELATTE_ANNUAL_RESET=false or uncommenting this option.
  // annualReset: false,
  // Set CAFELATTE_TURNSTILE_SITE_KEY and CAFELATTE_TURNSTILE_SECRET_KEY to protect code requests.
  // To restrict sign-in, set CAFELATTE_ALLOWED_EMAILS or uncomment these exact addresses.
  // access: {
  //   allowedEmails: ['prof@exemple.fr', 'collegue@exemple.fr']
  // },
  // To grant complimentary access on a paid instance, set CAFELATTE_BILLING_EXEMPT_EMAILS or configure:
  // billing: {
  //   exemptEmails: ['prof@exemple.fr']
  // },
  // Uncomment to override CAFELATTE_SENTRY_DSN for the browser and server.
  // sentryDsn: 'https://public@errors.example.org/42',
})
