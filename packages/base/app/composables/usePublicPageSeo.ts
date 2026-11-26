/** Set a public page's metadata and resolve share links against this application's origin. */
export function usePublicPageSeo({ title, description }: {
  title: string
  description: string
}) {
  const { origin } = useAppConfig()
  const { path } = useRoute()
  const image = origin + '/brand/cafe-latte-partage.png'
  const alt = 'Café Latte. ' + tagline + '. Un livre ouvert se dessine dans la mousse d’une tasse.'

  if (origin) useHead({ link: [{ rel: 'canonical', href: origin + path }] })

  useSeoMeta({
    title,
    description,
    ogTitle: title,
    ogDescription: description,
    ogUrl: origin ? origin + path : undefined,
    ogImage: image,
    ogImageType: 'image/png',
    ogImageWidth: 1200,
    ogImageHeight: 630,
    ogImageAlt: alt
  })
}
