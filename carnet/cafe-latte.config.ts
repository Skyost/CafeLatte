import { defineCafeLatteConfig } from './server/config.ts'

// Set instance-specific values here. Omitted fields use the environment and then application defaults.
export default defineCafeLatteConfig({
  // Uncomment to override CAFELATTE_SENTRY_DSN for the browser and server.
  // sentryDsn: 'https://public@errors.example.org/42',
})
