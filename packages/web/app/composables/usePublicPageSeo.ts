import { shareImage } from '@cafe-latte/shared/brand'

/**
 * Set the current public page’s title, description and social preview during setup.
 * The canonical URL uses the configured origin and route path, dropping the
 * query and fragment. With no public origin the preview image stays relative
 * and the page supplies neither a canonical link nor an Open Graph URL.
 */
export function usePublicPageSeo({ title, description }: {
  title: string
  description: string
}) {
  const { origin } = useAppConfig()
  const { path } = useRoute()
  const alt = 'Café Latte. ' + tagline + '. Un livre ouvert se dessine dans la mousse d’une tasse.'

  if (origin) {
    useHead({ link: [{ rel: 'canonical', href: origin + path }] })
  }

  useSeoMeta({
    title,
    description,
    ogTitle: title,
    ogDescription: description,
    ogUrl: origin ? origin + path : undefined,
    ogImage: origin + shareImage.src,
    ogImageType: 'image/png',
    ogImageWidth: shareImage.width,
    ogImageHeight: shareImage.height,
    ogImageAlt: alt
  })
}
