import { createStackParser, createTransport } from '@sentry/core'
import { ServerRuntimeClient, nodeStackLineParser } from '@sentry/core/server'
import { diagnosticCollection, diagnosticEvent } from '../../shared/diagnostics'
import loadConfig from '../../cafe-latte.config'

/**
 * Expose the effective public DSN on page requests and report eligible server failures through the
 * sanitized diagnostic transport when configured.
 */
export default defineNitroPlugin((nitro) => {
  // Nuxt serializes this request's public config for both SSR and client-only notebook routes.
  nitro.hooks.hook('request', (event) => {
    if (event.path.startsWith('/api/') || event.path.startsWith('/_nuxt/')) {
      return
    }
    useRuntimeConfig(event).public.sentryDsn = instanceConfig(event).sentryDsn
  })

  nitro.hooks.hook('error', async (error, { event }) => {
    if ('statusCode' in error && Number(error.statusCode) < 500) {
      return
    }
    const { sentryDsn } = event ? instanceConfig(event) : loadConfig()
    if (!sentryDsn) {
      return
    }
    // Keep transport promises inside their Worker request. Nitro waits for this hook via waitUntil.
    const client = new ServerRuntimeClient({
      dsn: sentryDsn,
      integrations: [],
      stackParser: createStackParser(nodeStackLineParser()),
      sendClientReports: false,
      dataCollection: diagnosticCollection,
      beforeSend: report => diagnosticEvent(report, 'serveur'),
      transport: options => createTransport(options, async ({ body }) => {
        const response = await fetch(options.url, {
          method: 'POST',
          body: typeof body === 'string' ? body : new Uint8Array(body),
          signal: AbortSignal.timeout(2000)
        })
        await response.body?.cancel()
        return {
          statusCode: response.status,
          headers: {
            'retry-after': response.headers.get('retry-after'),
            'x-sentry-rate-limits': response.headers.get('x-sentry-rate-limits')
          }
        }
      })
    })
    client.captureException(error.cause instanceof Error ? error.cause : error)
    await client.close(2000)
  })
})
