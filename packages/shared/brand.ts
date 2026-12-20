/** Public wording shared by Nuxt and the social preview artwork. */
export const tagline = 'Les cours au clair, le café encore chaud'
export const homeTitle = 'Café Latte · ' + tagline

/** Intrinsic sizes and public URLs used for layout, metadata and offline caching. */
export const logo = {
  width: 586,
  height: 144,
  light: '/brand/logo.svg',
  dark: '/brand/logo-reversed.svg',
  icon: '/brand/icon.svg'
} as const

/** Keep Open Graph metadata in sync with the rasterized preview. */
export const shareImage = { src: '/brand/share.png', width: 1200, height: 630 } as const

/** Home screen icon linked from both sites on Apple devices. */
export const touchIcon = { src: '/brand/apple-touch-icon.png', size: 180 } as const
