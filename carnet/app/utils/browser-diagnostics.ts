import { captureException, dedupeIntegration, globalHandlersIntegration, init } from '@sentry/browser'
import type { NuxtApp } from '#app'
import { diagnosticCollection, diagnosticEvent } from '#shared/diagnostics'

/** Install only error handlers, once the instance has opted in and the SDK has loaded. */
export function monitorBrowser(nuxt: NuxtApp, dsn: string) {
  init({
    dsn,
    defaultIntegrations: false,
    integrations: [globalHandlersIntegration(), dedupeIntegration()],
    dataCollection: diagnosticCollection,
    sendClientReports: false,
    transportOptions: {
      fetchOptions: {
        referrerPolicy: 'no-referrer',
        credentials: 'omit'
      }
    },
    beforeSend: event => diagnosticEvent(event, 'navigateur')
  })
  nuxt.hook('vue:error', (error) => {
    captureException(error)
  })
  nuxt.hook('app:error', (error) => {
    if (!error.statusCode || error.statusCode >= 500) {
      captureException(error)
    }
  })
}
