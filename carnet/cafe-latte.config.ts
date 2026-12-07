import { defineCafeLatteConfig } from './server/config.ts'

// Set instance-specific values here. Omitted fields use the environment and then application defaults.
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
