import type { PublicInstance } from '@cafe-latte/base/instance'

/** Fetch the public instance settings in the browser, including current mail and billing availability. */
export function usePublicInstance() {
  const { carnetOrigin } = useAppConfig()
  return useFetch<PublicInstance>(carnetOrigin + '/api/instance', {
    key: 'public-instance',
    credentials: 'omit',
    server: false
  })
}
