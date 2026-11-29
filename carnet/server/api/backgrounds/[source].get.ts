import artworks from '@cafe-latte/shared/artworks.json'
import { DomUtils, parseDocument } from 'htmlparser2'

/** The artwork changes at midnight in France, like the other photos of the day. */
const artworkDay = () => new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Paris' }).format(new Date())

export default defineCachedEventHandler(
  async (event) => {
    const source = getRouterParam(event, 'source')
    if (source === 'met') {
      const day = Date.parse(artworkDay() + 'T00:00:00Z') / 86_400_000
      const work = artworks[day % artworks.length]!
      return { url: work.image, credit: 'The Met · ' + work.title + ' · ' + work.artist, page: 'https://www.metmuseum.org/art/collection/search/' + work.id }
    }
    if (source !== 'bing' && source !== 'nasa') throw createError({ statusCode: 404 })
    const bing = 'https://www.bing.com'
    const nasa = 'https://www.nasa.gov'
    try {
      const response = await fetch(
        source === 'bing'
          ? bing + '/HPImageArchive.aspx?format=js&idx=0&n=1&mkt=fr-FR'
          : nasa + '/feeds/iotd-feed/',
        { signal: AbortSignal.timeout(8000) }
      )
      if (!response.ok) throw Error()
      const body = await limitedText(response.body, 1_000_000)
      if (source === 'bing') {
        const photo = JSON.parse(body).images?.[0]
        const url = new URL(photo.url, bing)
        if (url.origin !== bing || url.pathname !== '/th') throw Error()
        return { url: url.href, credit: String(photo.copyright || 'Bing'), page: bing }
      }
      const xml = parseDocument(body, { xmlMode: true })
      for (const item of DomUtils.getElementsByTagName('item', xml.children)) {
        const url = DomUtils.getElementsByTagName('enclosure', item.children)[0]?.attribs.url
        const title = DomUtils.getElementsByTagName('title', item.children)[0]
        const link = DomUtils.getElementsByTagName('link', item.children)[0]
        if (url?.startsWith(nasa + '/') && title)
          return {
            url,
            credit: 'NASA · ' + DomUtils.textContent(title),
            page:
              link && DomUtils.textContent(link).startsWith(nasa + '/') ? DomUtils.textContent(link) : nasa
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
      return source === 'met' ? source + '-' + artworkDay() : source
    }
  }
)
