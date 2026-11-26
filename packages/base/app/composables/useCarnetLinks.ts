/** Public entry points on the notebook's host, or relative paths when both apps share a host. */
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
