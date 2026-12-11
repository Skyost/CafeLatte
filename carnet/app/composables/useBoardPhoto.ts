import type { BoardLayout } from '#shared/board-layout'

/** Daily image and its attribution, kept together when the board refreshes. */
export interface BoardPhoto {
  /** Image decoded before it is shown in preview or projection. */
  url: string
  /** Attribution for this exact image. */
  credit: string
  /** Provider page opened from the credit. */
  page: string
  /** Same-origin copy available when the browser cannot reach Bing directly. */
  fallbackUrl?: string
}

/** Decode the image before replacing the current background. Cancel it when the screen changes. */
async function preload(url: string, request: AbortSignal) {
  const signal = AbortSignal.any([request, AbortSignal.timeout(12_000)])
  signal.throwIfAborted()
  const image = new Image()
  const cancel = () => image.removeAttribute('src')
  signal.addEventListener('abort', cancel, { once: true })
  try {
    image.src = url
    await image.decode()
  }
  finally {
    signal.removeEventListener('abort', cancel)
  }
}

/** Load the selected daily photo, retaining yesterday’s image and credit until its replacement is ready. */
export function useBoardPhoto(background: Ref<NonNullable<BoardLayout['background']>>, day: () => string) {
  const photo = ref<BoardPhoto>()
  const photoStatus = ref('')
  watch([background, day], ([source], [previous], onCleanup) => {
    if (source !== previous) {
      photo.value = undefined
    }
    photoStatus.value = ''
    if (source === 'chalk' || source === 'slate') {
      return
    }

    const request = new AbortController()
    let retry: ReturnType<typeof setTimeout>
    let delay = 5000
    onCleanup(() => {
      request.abort()
      clearTimeout(retry)
    })

    async function load() {
      try {
        const data = await $fetch<BoardPhoto>('/api/backgrounds/' + source, {
          signal: AbortSignal.any([request.signal, AbortSignal.timeout(12_000)]), retry: 0
        })
        let url = data.url
        try {
          await preload(url, request.signal)
        }
        catch (error) {
          if (request.signal.aborted || !data.fallbackUrl) {
            throw error
          }
          url = data.fallbackUrl
          await preload(url, request.signal)
        }
        if (request.signal.aborted) {
          return
        }
        photo.value = { ...data, url }
        photoStatus.value = ''
      }
      catch {
        if (request.signal.aborted) {
          return
        }
        photoStatus.value = photo.value
          ? 'Actualisation de la photo en attente. L’image précédente reste affichée.'
          : 'Photo indisponible pour le moment. Une nouvelle tentative est prévue.'
        retry = setTimeout(load, delay)
        delay = Math.min(delay * 2, 300_000)
      }
    }

    if (!photo.value) {
      photoStatus.value = 'Chargement de la photo…'
    }
    void load()
  }, { immediate: true })
  return { photo, photoStatus }
}
