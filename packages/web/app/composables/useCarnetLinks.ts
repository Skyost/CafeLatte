/**
 * Build sign-in, registration and legal links on the notebook’s configured origin.
 * With no separate origin the paths are relative to the current host. The local
 * entry point opens the sign-in page with the device-only notebook selected.
 */
export function useCarnetLinks() {
  const { carnetOrigin } = useAppConfig()
  const signIn = carnetOrigin + '/connexion'
  return {
    signIn,
    signUp: carnetOrigin + '/inscription',
    local: signIn + '?carnet=local',
    privacy: carnetOrigin + '/confidentialite',
    terms: carnetOrigin + '/conditions'
  }
}
