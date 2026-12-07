import type { PublicInstance } from '@cafe-latte/web/instance'

/**
 * Read the public settings of the linked notebook after hydration. The website
 * can be generated while the notebook is offline. Calls use the same Nuxt data
 * key and omit credentials, including when both applications share an origin.
 *
 * @returns Nuxt async data. Handle the initial empty value and request errors
 * before reading settings. Use `refresh` to retry against the same instance.
 */
export function usePublicInstance() {
  const { carnetOrigin } = useAppConfig()
  return useFetch<PublicInstance>(carnetOrigin + '/api/instance', {
    key: 'public-instance',
    credentials: 'omit',
    server: false
  })
}
