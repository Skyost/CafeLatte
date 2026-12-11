// Isolate the integration tests from all external provider accounts.
import { readFile } from 'node:fs/promises'

const originalFetch = globalThis.fetch
globalThis.fetch = async (input, options) => {
  const url = new URL(input instanceof Request ? input.url : input)
  if (url.hostname === '127.0.0.1') {
    return originalFetch(input, options)
  }
  if (url.hostname === 'school.example.invalid') {
    const date = new Date()
    date.setUTCHours(9, 0, 0, 0)
    const instant = date.toISOString().replaceAll('-', '').replaceAll(':', '').split('.')[0] + 'Z'
    return new Response(
      [
        'BEGIN:VCALENDAR',
        'VERSION:2.0',
        'BEGIN:VEVENT',
        'UID:test-course',
        'DTSTART:' + instant,
        'SUMMARY:Fractions',
        'END:VEVENT',
        'END:VCALENDAR'
      ].join('\r\n')
    )
  }
  if (url.hostname === 'api.revenuecat.com') {
    const id = url.pathname.match(/^\/v2\/projects\/proj_fixture\/customers\/([a-f0-9-]{36})\/subscriptions$/)?.[1]
    if (!id || url.searchParams.get('environment') !== 'production' || options?.redirect !== 'manual'
      || new Headers(options?.headers).get('Authorization') !== 'Bearer sk_fixture') {
      throw new Error('Unexpected RevenueCat request')
    }
    const state = (await readFile(process.env.MOCK_STATUS!, 'utf8')).trim()
    if (state === 'offline') {
      return new Response(null, { status: 503 })
    }
    if (state === 'redirect') {
      return Response.redirect('https://example.invalid', 302)
    }
    return Response.json({
      items: state === 'inactive'
        ? []
        : [{
            environment: state === 'sandbox' ? 'sandbox' : 'production',
            gives_access: state !== 'expired',
            entitlements: { items: [{ lookup_key: state === 'other' ? 'other' : 'carnet' }] },
            management_url: 'https://billing.example.invalid/manage'
          }],
      next_page: null
    })
  }
  throw new Error('Unexpected outgoing request in isolated provider test: ' + url.origin + url.pathname)
}
