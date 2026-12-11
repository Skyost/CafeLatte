import artworks from '@cafe-latte/shared/artworks.json'
import cleveland from '@cafe-latte/shared/cleveland.json'
import { DomUtils, parseDocument } from 'htmlparser2'

/** The artwork changes at midnight in France, like the other photos of the day. */
const artworkDay = () => new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Paris' }).format(new Date())

/**
 * Return the daily background URL, credit and source page. Museum selections use the Paris calendar
 * date and a local catalogue. Bing and NASA use cached provider responses.
 */
export default defineCachedEventHandler(
  async (event) => {
    const source = getRouterParam(event, 'source')
    if (source === 'met' || source === 'cleveland') {
      const day = Date.parse(artworkDay() + 'T00:00:00Z') / 86_400_000
      const collection = source === 'met' ? artworks : cleveland
      const work = collection[day % collection.length]!
      const museum = source === 'met' ? 'The Met' : 'Cleveland Museum of Art'
      const base = source === 'met' ? 'https://www.metmuseum.org/art/collection/search/' : 'https://www.clevelandart.org/art/'
      return { url: work.image, credit: [museum, work.title, work.artist].join(' · '), page: base + work.id }
    }
    if (source !== 'bing' && source !== 'nasa') {
      throw createError({ statusCode: 404 })
    }
    const bing = 'https://www.bing.com'
    const nasa = 'https://www.nasa.gov'
    try {
      const response = await fetch(
        source === 'bing'
          ? bing + '/HPImageArchive.aspx?format=js&idx=0&n=1&mkt=fr-FR'
          : nasa + '/feeds/iotd-feed/',
        { signal: AbortSignal.timeout(8000) }
      )
      if (!response.ok) {
        throw Error()
      }
      const body = await limitedText(response.body, 1_000_000)
      if (source === 'bing') {
        const photo = JSON.parse(body).images?.[0]
        const url = new URL(photo.url, bing)
        const id = url.searchParams.get('id')
        if (url.origin !== bing || url.pathname !== '/th' || !id) {
          throw Error()
        }
        return {
          url: url.href, credit: String(photo.copyright || 'Bing'), page: bing,
          fallbackUrl: '/api/backgrounds/bing-image?id=' + encodeURIComponent(id)
        }
      }
      const xml = parseDocument(body, { xmlMode: true })
      for (const item of DomUtils.getElementsByTagName('item', xml.children)) {
        const url = DomUtils.getElementsByTagName('enclosure', item.children)[0]?.attribs.url
        const title = DomUtils.getElementsByTagName('title', item.children)[0]
        const link = DomUtils.getElementsByTagName('link', item.children)[0]
        if (url?.startsWith(nasa + '/') && title) {
          return {
            url,
            credit: 'NASA · ' + DomUtils.textContent(title),
            page:
              link && DomUtils.textContent(link).startsWith(nasa + '/') ? DomUtils.textContent(link) : nasa
          }
        }
      }
      throw Error()
    }
    catch {
      throw createError({ statusCode: 503, statusMessage: 'Image du jour indisponible' })
    }
  },
  {
    maxAge: 3600,
    getKey(event) {
      const source = getRouterParam(event, 'source') || ''
      return ['bing', 'met', 'cleveland'].includes(source) ? source + '-' + artworkDay() : source
    }
  }
)
