/**
 * Load browser diagnostics only when the instance supplies a DSN. A failed optional import leaves
 * the notebook available.
 */
export default defineNuxtPlugin(async (nuxt) => {
  const { sentryDsn } = useRuntimeConfig().public
  if (!sentryDsn) {
    return
  }
  // A blocked diagnostic bundle must never prevent the notebook from opening.
  const module = await import('~/utils/browser-diagnostics').catch(() => undefined)
  module?.monitorBrowser(nuxt, sentryDsn)
})
